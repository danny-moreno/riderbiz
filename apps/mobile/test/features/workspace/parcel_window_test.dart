import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart' show RiderBizDatabase;
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_port.dart';
import 'package:riderbiz_mobile/features/workspace/native_route_engine.dart';
import 'package:riderbiz_mobile/features/workspace/next_stop_announcement.dart';
import 'package:riderbiz_mobile/features/workspace/parcel_observations.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

// F4 (Danny, 05-12-2026): «Urgente» and the window are noted in the
// observations while reading; pickups take a time limit. Synthetic data.

Map<String, dynamic> _job(int id, String stop, {List<String> tags = const [], Map? window}) => {
  'id': id, 'kind': 'delivery', 'status': 'pending', 'fixture': true, 'stop': stop,
  'zone': 'A1', 'lat': 42.81 + id / 1000, 'lon': -1.64,
  'observationTags': tags, 'parcelWindow': ?window,
};

class _Engine extends NativeRouteEngine {
  _Engine(RiderBizDatabase database, {this.failWithWindows = false}) : super(database: database);
  final bool failWithWindows;
  final seen = <RouteOptimizationRequest>[];
  @override
  Future<RouteCandidate> calculate(RouteOptimizationRequest input,
      RouteOptimizationCancellationSignal signal) async {
    seen.add(input);
    if (failWithWindows && input.plan.tasks.any((t) => t.timeWindow != null)) {
      throw const RouteOptimizationFailure(
        type: RouteOptimizationFailureType.incompleteSolution, message: 'unassigned');
    }
    return RouteCandidate(stopOrder: input.plan.stops.map((s) => s.id).toList(),
      vehicleLegs: const [], metrics: RouteMetrics(distanceMeters: 0,
        travelDuration: Duration.zero, serviceDuration: Duration.zero,
        calculationDuration: Duration.zero),
      explanation: const OptimizationExplanation(summary: 'Prueba'));
  }
}

void main() {
  const start = RouteCoordinate(latitude: 42.81, longitude: -1.64);

  test('a window is read back only when it is valid', () {
    expect(ParcelWindow.of({'parcelWindow': {'to': 840}}), const ParcelWindow(to: 840));
    expect(ParcelWindow.of({'parcelWindow': {'from': 900, 'to': 840}}), isNull);
    expect(const ParcelWindow(to: 840).label, 'Antes de las 14:00');
    expect(const ParcelWindow(from: 540, to: 840).label, 'De 9:00 a 14:00');
    expect(stopWindowOf([{'parcelWindow': {'to': 1200}}, {'parcelWindow': {'to': 600}}]),
        const ParcelWindow(to: 600));
  });

  test('the window goes to the engine for today; an ended one is left out', () {
    final departure = DateTime(2026, 12, 5, 8).toUtc();
    final w = NativeRouteEngine.noteWindow({'parcelWindow': {'from': 540, 'to': 840}}, departure)!;
    expect(w.startsAt, DateTime(2026, 12, 5, 9).toUtc());
    expect(w.endsAt, DateTime(2026, 12, 5, 14).toUtc());
    expect(NativeRouteEngine.noteWindow({'parcelWindow': {'to': 480}}, departure), isNull);
  });

  test('«Urgente» is urgent and placed within the hour', () async {
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final store = WorkspaceStore(memoryOnly: true)
      ..setup = {'workRouteId': 'F4'}
      ..jobs = [_job(1, 'S1', tags: ['urgent']), _job(2, 'S2')];
    addTearDown(store.dispose);
    final request = await _Engine(database).request(store, start);
    final urgent = request.plan.tasks.firstWhere((t) => t.stopId == 'S1');
    expect(urgent.priority, RoutePriority.urgent);
    expect(urgent.timeWindow!.endsAt.difference(request.departureAt), NativeRouteEngine.urgentWithin);
    expect(request.plan.tasks.firstWhere((t) => t.stopId == 'S2').timeWindow, isNull);
  });

  test('when no order keeps every window the route is still proposed and says so', () async {
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final store = WorkspaceStore(memoryOnly: true)
      ..setup = {'workRouteId': 'F4-MISS'}
      ..jobs = [_job(1, 'S1', window: {'from': 0, 'to': 23 * 60 + 59}), _job(2, 'S2', tags: ['urgent'])];
    addTearDown(store.dispose);
    final engine = _Engine(database, failWithWindows: true);
    final proposal = await engine.propose(store, start, RouteOptimizationCancellationSignal());
    expect(proposal.windows, 2);
    expect(proposal.windowsMissed, 2);
    expect(engine.seen.last.plan.tasks.every((t) => t.timeWindow == null), isTrue);
  });

  test('the voice says the window of the stop', () {
    final text = nextStopAnnouncement([_job(1, 'S1', tags: ['urgent'], window: {'to': 840})]);
    expect(text, contains('Es urgente.'));
    expect(text, contains('Antes de las 14:00.'));
  });

  testWidgets('a window shortcut saves and closes; pickups ask for a time limit', (tester) async {
    ParcelObservation? result;
    Future<void> open(bool pickup) async {
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => TextButton(
        onPressed: () async => result = await showParcelObservationSheet(context, pickup: pickup),
        child: const Text('abrir')))));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }
    await open(false);
    expect(find.text('Franja de entrega'), findsOneWidget);
    expect(find.text('Urgente'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('observation-window-1')));
    await tester.pumpAndSettle();
    expect(result!.window, const ParcelWindow(to: 14 * 60));
    expect(find.text('Franja de entrega'), findsNothing);
    await open(true);
    expect(find.text('Hora límite o franja de recogida'), findsOneWidget);
    await tester.tap(find.text('Antes de las 13:00'));
    await tester.pumpAndSettle();
    expect(result!.window, const ParcelWindow(to: 13 * 60));
  });
}
