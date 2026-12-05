import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart' show RiderBizDatabase;
import 'package:riderbiz_mobile/features/route_optimization/accepted_route_store.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_port.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_placement.dart';
import 'package:riderbiz_mobile/features/workspace/native_route_engine.dart';
import 'package:riderbiz_mobile/features/workspace/workday_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

// RB-RUTA-043 (Danny, 05-12-2026): F1 saving in the question, F3 packages
// placed in the rider's order, F2 «Deshacer» for 10 s. Synthetic stops only.

const _start = RouteCoordinate(latitude: 42.8100, longitude: -1.6400);
RouteCoordinate _at(double north) =>
    RouteCoordinate(latitude: 42.8100 + north, longitude: -1.6400);

Map<String, dynamic> _job(int id, String stop, double north) => {
  'id': id, 'kind': 'delivery', 'status': 'pending', 'fixture': true,
  'stop': stop, 'zone': 'A1', 'address': 'Calle ficticia $id',
  'lat': _at(north).latitude, 'lon': _at(north).longitude,
};

RouteMetrics _metrics(int minutes, int meters, [Duration service = Duration.zero]) =>
    RouteMetrics(distanceMeters: meters, travelDuration: Duration(minutes: minutes),
      serviceDuration: service, calculationDuration: Duration.zero);

class _Engine extends NativeRouteEngine {
  _Engine(RiderBizDatabase database, {required int baselineMinutes, this.order})
    : super(database: database, travel: (start, order, at, service) async =>
        _metrics(baselineMinutes, 7200, service));
  final List<String>? order;
  @override
  Future<RouteCandidate> calculate(RouteOptimizationRequest input,
      RouteOptimizationCancellationSignal signal) async => RouteCandidate(
    stopOrder: order ?? input.plan.stops.map((s) => s.id).toList(),
    vehicleLegs: const [],
    metrics: _metrics(10, 1000, const Duration(minutes: 2)),
    explanation: const OptimizationExplanation(summary: 'Prueba'),
  );
  @override
  Future<List<RouteCoordinate>> geometry(List<Map<String, dynamic>> jobs,
      List<String> order, RouteCoordinate start) async => [start];
}

class _Tiles extends TileProvider {
  static final bytes = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgYGBgAAAABQABpfZFQAAAAABJRU5ErkJggg==');
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) => MemoryImage(bytes);
}

Future<WorkspaceStore> _open(WidgetTester tester, RiderBizDatabase database,
    NativeRouteEngine engine, {List<String>? usual}) async {
  await tester.binding.setSurfaceSize(const Size(390, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final store = WorkspaceStore(memoryOnly: true)
    ..setup = {'workRouteId': 'FLOW-SAVING', 'role': 'owner', 'usualStreets': ?usual}
    ..shiftStarted = true
    ..jobs = [for (final j in [_job(1, 'S1', 0.001), _job(2, 'S2', 0.002)]) {...j, 'cp': '31001'}];
  addTearDown(store.dispose);
  await tester.pumpWidget(MaterialApp(
    theme: riderBizTheme(brightness: Brightness.light),
    home: WorkdayScreen(store: store, database: database, engine: engine,
      mapTileProvider: _Tiles(), simulation: true)));
  await tester.pumpAndSettle();
  final prepare = find.byKey(const Key('workday-prepare-route'));
  await tester.ensureVisible(prepare);
  await tester.tap(prepare);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1500));
  await tester.pumpAndSettle();
  return store;
}

void main() {
  group('RoutePlacement', () {
    final at = {'A': _at(0.001), 'B': _at(0.003), 'C': _at(0.005), 'N': _at(0.002)};

    test('nearest order goes to the closest stop each time', () {
      expect(RoutePlacement.nearestOrder(_start, {'C': at['C']!, 'A': at['A']!, 'B': at['B']!}),
          ['A', 'B', 'C']);
    });

    test('a stop coming back is placed where it adds least; the rest keeps its order', () {
      expect(RoutePlacement.place(_start, ['A', 'B', 'C'], ['N'], at), ['A', 'N', 'B', 'C']);
      // The rider's own order, even if not the shortest, never changes.
      expect(RoutePlacement.place(_start, ['C', 'A', 'B'], ['N'], at).where((s) => s != 'N'),
          ['C', 'A', 'B']);
    });

    test('the saving line says minutes and km, or that it is not worth it', () {
      expect(savingLine(_metrics(10, 1000), _metrics(28, 7200), against: 'tu orden actual'),
          'Ahorras 18 min y 6,2 km frente a tu orden actual');
      expect(savingLine(_metrics(10, 1000), _metrics(13, 1500), against: 'repartir por cercanía'),
          'Optimizar apenas ahorra tiempo frente a repartir por cercanía');
      expect(savesEnough(_metrics(10, 1000), _metrics(15, 1000)), isTrue);
      expect(savesEnough(_metrics(10, 1000), _metrics(14, 1000)), isFalse);
    });
  });

  test('F3: packages coming back are placed in the accepted order; nothing is saved until accepted', () async {
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final store = WorkspaceStore(memoryOnly: true)
      ..setup = {'workRouteId': 'FLOW-PLACE', 'role': 'owner'}
      ..jobs = [_job(1, 'S1', 0.001), _job(2, 'S2', 0.003), _job(3, 'S3', 0.005)];
    addTearDown(store.dispose);
    final engine = _Engine(database, baselineMinutes: 12, order: ['S3', 'S1', 'S2', 'S4']);
    await AcceptedRouteStore(database).save(routeId: 'FLOW-PLACE',
      candidate: RouteCandidate(stopOrder: const ['S1', 'S2', 'S3'], vehicleLegs: const [],
        metrics: _metrics(9, 900), explanation: const OptimizationExplanation(summary: 'antes')),
      acceptedAt: DateTime.utc(2026, 12, 5));
    store.jobs = [...store.jobs, _job(4, 'S4', 0.002)];
    final proposal = await engine.propose(store, _start, RouteOptimizationCancellationSignal());
    final placed = proposal.placed!;
    expect(placed.order, ['S1', 'S4', 'S2', 'S3']);
    expect(placed.added, 1);
    expect(placed.measured, isTrue);
    expect((await engine.load(store))!.stopOrder, ['S1', 'S2', 'S3']);
    final accepted = await placed.accept(RouteOptimizationCancellationSignal());
    expect(accepted.stopOrder, ['S1', 'S4', 'S2', 'S3']);
    // F2: the previous order comes back as it was.
    await engine.restore(store, AcceptedRouteSnapshot(routeId: 'FLOW-PLACE',
      stopOrder: const ['S1', 'S2', 'S3'], metrics: _metrics(9, 900),
      acceptedAt: DateTime.utc(2026, 12, 5)));
    expect((await engine.load(store))!.stopOrder, ['S1', 'S2', 'S3']);
  });

  testWidgets('F1: the question says what optimising saves; F2: «Deshacer» goes back', (tester) async {
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final store = await _open(tester, database, _Engine(database, baselineMinutes: 28));
    expect(find.text('Ahorras 18 min y 6,2 km frente a repartir por cercanía'), findsOneWidget);
    expect(tester.widget(find.byKey(const Key('route-accept-optimization'))), isA<FilledButton>());
    await tester.tap(find.byKey(const Key('route-accept-optimization')));
    await tester.pumpAndSettle();
    expect(find.text('Ruta optimizada'), findsOneWidget);
    expect(store.deliveryByLocation, isFalse);
    await tester.tap(find.byKey(const Key('route-undo')));
    await tester.pumpAndSettle();
    // No order before: back to delivering by location, as «NO optimizar».
    expect(store.deliveryByLocation, isTrue);
    expect(find.byKey(const Key('route-undo-bar')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('F1: little saving recommends keeping «NO optimizar»; the banner goes after 10 s', (tester) async {
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await _open(tester, database, _Engine(database, baselineMinutes: 12));
    expect(find.text('Optimizar apenas ahorra tiempo frente a repartir por cercanía'), findsOneWidget);
    expect(tester.widget(find.byKey(const Key('route-decline-optimization'))), isA<FilledButton>());
    expect(tester.widget(find.byKey(const Key('route-accept-optimization'))), isA<TextButton>());
    await tester.tap(find.byKey(const Key('route-accept-optimization')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('route-undo-bar')), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('route-undo-bar')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('F5: with a usual order, «Mi orden habitual» or «Optimizar» with the saving', (tester) async {
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final store = await _open(tester, database, _Engine(database, baselineMinutes: 28),
        usual: ['31001|calle ficticia']);
    expect(find.text('¿Sigues tu orden habitual u optimizas?'), findsOneWidget);
    expect(find.text('Optimizar ahorra 18 min y 6,2 km frente a tu orden habitual'), findsOneWidget);
    expect(tester.widget(find.byKey(const Key('route-accept-optimization'))), isA<FilledButton>());
    await tester.tap(find.byKey(const Key('route-usual-order')));
    await tester.pumpAndSettle();
    expect(store.deliveryByLocation, isFalse);
    expect(tester.takeException(), isNull);
  });
}
