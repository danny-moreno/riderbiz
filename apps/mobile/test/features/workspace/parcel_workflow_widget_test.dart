import 'package:riderbiz_mobile/features/operator_settings/add_operator_service.dart';
import 'package:riderbiz_mobile/features/route_optimization/local_approximate_route_adapter.dart';
import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart' show RiderBizDatabase;
import 'package:riderbiz_mobile/features/route_optimization/accepted_route_store.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_port.dart';
import 'package:riderbiz_mobile/features/workspace/native_route_engine.dart';
import 'package:riderbiz_mobile/features/workspace/next_stop_sheet.dart';
import 'package:riderbiz_mobile/features/workspace/parcel_workflow.dart';
import 'package:riderbiz_mobile/features/workspace/workday_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';
import 'package:riderbiz_mobile/theme/riderbiz_palette.dart';

Map<String, dynamic> _job(int id, String stop) => {
  'id': id, 'kind': 'delivery', 'status': 'pending', 'fixture': true,
  'stop': stop, 'zone': 'A1', 'address': 'Calle ficticia $stop',
  'lat': 42.812, 'lon': -1.645,
};
class _Tiles extends TileProvider {
  static final bytes = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgYGBgAAAABQABpfZFQAAAAABJRU5ErkJggg==');
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) => MemoryImage(bytes);
}
class _Engine extends NativeRouteEngine {
  _Engine(RiderBizDatabase database) : super(database: database);
  @override
  Future<AcceptedRouteSnapshot?> load(WorkspaceStore store) async => null;
  @override
  Future<RouteCandidate> calculate(RouteOptimizationRequest input,
    RouteOptimizationCancellationSignal signal) async => RouteCandidate(
      stopOrder: input.plan.stops.map((stop) => stop.id).toList(),
      vehicleLegs: const [],
      metrics: RouteMetrics(distanceMeters: 1000,
        travelDuration: const Duration(minutes: 10),
        serviceDuration: const Duration(minutes: 20),
        calculationDuration: const Duration(milliseconds: 1)),
      explanation: const OptimizationExplanation(summary: 'Prueba de decisión'),
    );
  @override
  Future<List<RouteCoordinate>> geometry(List<Map<String, dynamic>> jobs,
      List<String> order, RouteCoordinate start) async => [
        start, const RouteCoordinate(latitude: 42.815, longitude: -1.643)];
}
class _OfflineEngine extends _Engine {
  _OfflineEngine(super.database, {this.approximateOnPhone = false});
  final bool approximateOnPhone;
  // Without the phone's approximate order, the offline notice appears.
  @override
  RouteOptimizationPort? get fallback =>
      approximateOnPhone ? const LocalApproximateRouteAdapter() : null;
  @override
  Future<RouteCandidate> calculate(RouteOptimizationRequest input,
      RouteOptimizationCancellationSignal signal) async =>
      throw const RouteOptimizationFailure(type: RouteOptimizationFailureType.unavailable, message: 'offline');
}
Widget _app(Widget child, {bool dark = false, double scale = 1, bool reduced = false}) => MaterialApp(
  theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: reduced),
    child: child!,
  ),
  home: child,
);

void main() {
  setUpAll(() async {
    final loader = FontLoader('Poppins');
    for (final name in ['Poppins-Regular.ttf', 'Poppins-SemiBold.ttf', 'Poppins-Bold.ttf']) {
      loader.addFont(rootBundle.load('assets/fonts/$name'));
    }
    await loader.load();
  });
  for (final width in [320.0, 390.0]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('parcel actions are symmetric and stay until save width=$width dark=$dark scale=$scale',
          (tester) async {
            await tester.binding.setSurfaceSize(Size(width, 1100));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            var result = Completer<bool>();
            String? outcome;
            var removed = false;
            await tester.pumpWidget(_app(Scaffold(body: StatefulBuilder(
              builder: (context, update) => ListView(children: [
                if (!removed)
                  ParcelActionCard(
                    key: const Key('action-card'), job: _job(1, 'S1'),
                    observations: const Text('Opcional'),
                    onResult: (value, _) { outcome = value; return result.future; },
                    onHandled: () => update(() => removed = true),
                  ),
              ]),
            )), dark: dark, scale: scale));
            await tester.pumpAndSettle();
            // Action first, then portal and floor, then the van zone.
            final action = tester.getRect(find.byKey(const ValueKey('parcel-action-1')));
            final place = tester.getRect(find.byKey(const ValueKey('parcel-place-1')));
            final zone = tester.getRect(find.byKey(const ValueKey('parcel-zone-1')));
            expect(action.top, lessThan(place.top));
            expect(place.top, lessThan(zone.top));
            expect(find.text('Entrega'), findsOneWidget);
            expect(find.text('Zona A1'), findsOneWidget);
            final delivered = find.byKey(const ValueKey('deliver-job-1'));
            final failed = find.byKey(const ValueKey('fail-job-1'));
            final a = tester.getRect(delivered), b = tester.getRect(failed);
            expect(a.top, closeTo(b.top, .01));
            expect(a.width, closeTo(b.width, .01));
            expect(a.height, closeTo(b.height, .01));
            expect(a.height, greaterThanOrEqualTo(48));
            await tester.tap(delivered);
            await tester.pump();
            expect(outcome, 'delivered');
            expect(tester.widget<OutlinedButton>(failed).onPressed, isNull);
            expect(removed, isFalse);
            expect(find.byKey(const Key('action-card')), findsOneWidget);
            result.complete(false);
            await tester.pumpAndSettle();
            expect(removed, isFalse);
            expect(find.byKey(const Key('action-card')), findsOneWidget);
            result = Completer<bool>();
            await tester.tap(failed);
            result.complete(true);
            await tester.pumpAndSettle();
            expect(outcome, 'absent');
            expect(removed, isTrue);
            // The list owner removes a handled card, as the real stop sheet does.
            // A removed widget has no render size to query.
            expect(find.byKey(const Key('action-card')), findsNothing);
            expect(tester.takeException(), isNull);
          });

        testWidgets('closure decisions and retry cards remain usable width=$width dark=$dark scale=$scale',
          (tester) async {
            await tester.binding.setSurfaceSize(Size(width, 1000));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final pending = Completer<void>();
            var fail = true;
            var returns = 0;
            var deliveries = 0;
            bool? saved;
            final job = {..._job(2, 'S1'),
              'id': 'OCR-5ab61a49191775b7557754ecfb7310f4', 'status': 'absent'};
            await tester.pumpWidget(_app(Scaffold(body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  saved = await showDialog<bool>(context: context,
                    builder: (_) => ParcelConfirmationDialog(
                      title: 'Revisar pendiente al cierre', message: '', job: job,
                      confirmLabel: 'Entregado', successLabel: 'Entrega confirmada',
                      onConfirm: () async { deliveries++; },
                      onReturn: () async {
                        returns++;
                        if (fail) { throw StateError('storage unavailable'); }
                        await pending.future;
                      },
                    ));
                },
                child: const Text('Revisar'),
              ),
            )), dark: dark, scale: scale));
            await tester.tap(find.text('Revisar'));
            await tester.pumpAndSettle();
            final delivered = find.byKey(const Key('confirm-parcel-result'));
            final returned = find.byKey(const Key('closure-return-to-operator'));
            final back = find.byKey(const Key('closure-back-to-delivery'));
            final a = tester.getRect(delivered), b = tester.getRect(returned);
            expect(a.width, closeTo(b.width, .01));
            expect(a.height, greaterThanOrEqualTo(48));
            expect(b.height, greaterThanOrEqualTo(48));
            if (scale == 1) {
              expect(a.top, closeTo(b.top, .01));
              expect(a.height, closeTo(b.height, .01));
              expect(b.left - a.right, greaterThanOrEqualTo(12));
            } else {
              expect(b.top, greaterThan(a.bottom));
            }
            expect(tester.getRect(back).top, greaterThan(b.bottom));
            final fill = tester.widget<OutlinedButton>(delivered).style!
                .backgroundColor!.resolve({});
            expect(fill, isNot(RiderBizPalette.volt));
            await tester.ensureVisible(returned);
            await tester.pumpAndSettle();
            await tester.tap(returned);
            await tester.pumpAndSettle();
            expect(find.textContaining('No se pudo guardar'), findsOneWidget);
            expect(saved, isNull);
            fail = false;
            await tester.ensureVisible(returned);
            await tester.pumpAndSettle();
            await tester.tap(returned);
            await tester.pump();
            expect(tester.widget<OutlinedButton>(delivered).onPressed, isNull);
            expect(tester.widget<OutlinedButton>(back).onPressed, isNull);
            pending.complete();
            await tester.pumpAndSettle();
            expect(saved, isTrue);
            expect(returns, 2);
            expect(deliveries, 0);

            var retried = 0;
            var closed = 0;
            await tester.pumpWidget(_app(Scaffold(body: ParcelDetailsSheet(
              onClose: () => closed++,
              footer: OutlinedButton(onPressed: () {},
                child: const Text('Revisar para cerrar jornada')),
              children: [ParcelIdentityCard(job: job, onRetry: () => retried++)],
            )), dark: dark, scale: scale));
            await tester.pumpAndSettle();
            expect(find.text('Calle ficticia S1'), findsOneWidget);
            // The operator of the package, never an internal identifier.
            expect(find.text('ID …fb7310f4'), findsNothing);
            expect(find.byKey(ValueKey('pending-operator-${job['id']}')), findsOneWidget);
            final retry = find.byKey(ValueKey('retry-job-${job['id']}'));
            await tester.ensureVisible(retry);
            await tester.pumpAndSettle();
            await tester.tap(retry);
            await tester.pump();
            expect(retried, 1);
            final close = find.byKey(const Key('parcel-details-close'));
            expect(close.hitTestable(), findsOneWidget);
            expect(tester.getRect(find.text('Revisar para cerrar jornada')).bottom,
                lessThan(tester.getRect(close).top));
            await tester.tap(close);
            await tester.pump();
            expect(closed, 1);
            expect(tester.takeException(), isNull);
          });
      }
    }
  }

  testWidgets('confirmation retries a failed write and shows success only after commit', (tester) async {
    var fail = true;
    var writes = 0;
    bool? saved;
    await tester.pumpWidget(_app(Scaffold(body: Builder(builder: (context) => TextButton(
      onPressed: () async { saved = await showDialog<bool>(context: context,
        builder: (_) => ParcelConfirmationDialog(
          title: '¿Confirmar entrega?', message: 'Paquete #1',
          successLabel: 'Entrega confirmada',
          onConfirm: () async {
            if (fail) throw StateError('storage unavailable');
            writes++;
          },
        )); },
      child: const Text('Abrir'),
    )))));
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    await tester.tap(find.byKey(const Key('confirm-parcel-result')));
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudo guardar'), findsOneWidget);
    expect(saved, isNull);
    expect(writes, 0);
    fail = false;
    await tester.tap(find.byKey(const Key('confirm-parcel-result')));
    await tester.pump();
    expect(find.text('Entrega confirmada'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(saved, isTrue);
    expect(writes, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('«Preparar ruta» without the route engine: the work goes on by location (RB-QA-001)', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final store = WorkspaceStore(memoryOnly: true)
      ..setup = {'workRouteId': 'FLOW-OFFLINE', 'role': 'owner'}
      ..shiftStarted = true
      ..jobs = [_job(1, 'S1'), _job(2, 'S2')];
    addTearDown(store.dispose);
    await tester.pumpWidget(_app(WorkdayScreen(store: store, database: database,
      engine: _OfflineEngine(database), mapTileProvider: _Tiles(), simulation: true)));
    await tester.pumpAndSettle();
    final prepare = find.byKey(const Key('workday-prepare-route'));
    await tester.ensureVisible(prepare);
    await tester.tap(prepare);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('route-offline')), findsOneWidget);
    await tester.tap(find.byKey(const Key('route-offline-location')));
    await tester.pumpAndSettle();
    expect(store.deliveryByLocation, isTrue);
    expect(find.byKey(const Key('route-offline')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without the route engine the phone asks with an approximate order', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final store = WorkspaceStore(memoryOnly: true)
      ..setup = {'workRouteId': 'FLOW-APPROX', 'role': 'owner'}
      ..shiftStarted = true
      ..jobs = [_job(1, 'S1'), _job(2, 'S2')];
    addTearDown(store.dispose);
    await tester.pumpWidget(_app(WorkdayScreen(store: store, database: database,
      engine: _OfflineEngine(database, approximateOnPhone: true), mapTileProvider: _Tiles(), simulation: true)));
    await tester.pumpAndSettle();
    final prepare = find.byKey(const Key('workday-prepare-route'));
    await tester.ensureVisible(prepare);
    await tester.tap(prepare);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('route-offline')), findsNothing);
    expect(find.byKey(const Key('route-approximate')), findsOneWidget);
    expect(find.byKey(const Key('route-accept-optimization')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final reduced in [false, true]) {
  testWidgets('delivery removal, pending flight, next stop and operator-return closure work together reduced=$reduced', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final store = WorkspaceStore(memoryOnly: true)
      ..setup = {'workRouteId': 'FLOW-UI', 'role': 'owner'}
      ..shiftStarted = true
      // Two floors of one portal: one card each (Danny, 05-12-2026).
      ..jobs = [{..._job(1, 'S1'), 'address': 'Calle ficticia 1, 1º A'},
        {..._job(2, 'S1'), 'address': 'Calle ficticia 1, 2º B'}, _job(3, 'S2')];
    addTearDown(store.dispose);
    await tester.pumpWidget(_app(WorkdayScreen(store: store, database: database,
      engine: _Engine(database), mapTileProvider: _Tiles(), simulation: true), reduced: reduced));
    await tester.pumpAndSettle();
    final prepare = find.byKey(const Key('workday-prepare-route'));
    await tester.ensureVisible(prepare);
    await tester.tap(prepare);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(find.text('¿Deseas optimizar?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('route-accept-optimization')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('next-stop-open-packages')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('deliver-job-1')));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    await tester.tap(find.byKey(const Key('confirm-parcel-result')));
    await tester.pumpAndSettle();
    expect(store.jobs.first['status'], 'delivered');
    expect(find.byKey(const ValueKey('parcel-actions-1')), findsNothing);
    expect(find.byKey(const ValueKey('parcel-actions-2')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fail-job-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-parcel-result')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byKey(const Key('parcel-to-pending-flight')), reduced ? findsNothing : findsOneWidget);
    await tester.pumpAndSettle();
    expect(store.jobs[1]['status'], 'absent');
    expect(store.jobs[1]['retryToday'], isTrue);
    expect(find.byType(ParcelDetailsSheet), findsNothing);
    expect(tester.widget<NextStopSummary>(find.byType(NextStopSummary)).jobs.single['id'], 3);
    expect(tester.widget<PendingPackagesButton>(find.byType(PendingPackagesButton)).count, 1);
    await tester.tap(find.byType(PendingPackagesButton));
    await tester.pumpAndSettle();
    expect(find.text('Intentar más tarde'), findsOneWidget);
    expect(find.byKey(const ValueKey('retry-job-2')), findsOneWidget);
    // RB-PUNTO-001: one tap confirms the result from the pending card.
    expect(find.byKey(const ValueKey('pending-point-2')), findsNothing); // no network switched on
    await tester.tap(find.byKey(const ValueKey('pending-deliver-2')));
    await tester.pumpAndSettle();
    expect(store.jobs[1]['status'], 'delivered');
    expect(find.byKey(const ValueKey('pending-identity-2')), findsNothing);
    await tester.tap(find.byKey(const Key('pending-queue-close')));
    await tester.pumpAndSettle();
    expect(tester.widget<PendingPackagesButton>(find.byType(PendingPackagesButton)).count, 0);
    await tester.tap(find.byTooltip('Más'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('close-workday')));
    await tester.pumpAndSettle();
    // RB-RUTA-040 P4: the one-by-one review is still available.
    expect(find.text('Devolver 1 y cerrar'), findsOneWidget);
    await tester.tap(find.byKey(const Key('closure-review')));
    await tester.pumpAndSettle();
    expect(find.text('Revisar pendiente al cierre'), findsOneWidget);
    expect(find.byType(CalendarDatePicker), findsNothing);
    // RB-PUNTO-001: the approved pending card, also in the one-by-one review.
    expect(find.byKey(const ValueKey('pending-identity-3')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pending-fail-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar cierre'));
    await tester.pumpAndSettle();
    final summary = store.currentWorkdayClosure!;
    expect(summary['delivered'], 2);
    expect(summary['failedDeliveries'], 1);
    expect(summary['returnedToOperator'], 1);
    expect(summary['rescheduledDeliveries'], 0);
    expect(summary['pending'], 0);
    expect(summary['incomeByCurrency'], isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await store.beginNextWorkday();
    expect(store.jobs, isEmpty);
    expect(tester.takeException(), isNull);
  });
  }

  testWidgets('RB-PUNTO-001: pending card leaves a package at the operator network, or retries it in the optimiser', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    // Danny, 05-12-2026: a delivery at a point takes the delivery tariff.
    final gls = await tester.runAsync(() async {
      await AddOperatorService(database).save(AddOperatorRequest(id: 'T-GLS', name: 'GLS',
          deliveryMinor: 150, pickupMinor: 90, at: DateTime.now(), duration: OperatorDuration.permanent));
      return (await database.select(database.logisticsOperators).getSingle()).id;
    });
    Map<String, dynamic> failed(int id, String stop) => {..._job(id, stop),
      'status': 'absent', 'retryToday': true, 'resolved': false, 'carrierName': 'GLS', 'carrierId': gls};
    // Simulation: its fixtures take the tariffs like real packages.
    final store = WorkspaceStore(memoryOnly: true, isSimulation: true)
      ..setup = {'workRouteId': 'FLOW-POINT', 'role': 'owner', 'pickupNetworks': ['gls']}
      ..shiftStarted = true
      ..jobs = [_job(1, 'S1'), failed(2, 'S2'), failed(3, 'S3')];
    addTearDown(store.dispose);
    await tester.pumpWidget(_app(WorkdayScreen(store: store, database: database,
      engine: _Engine(database), mapTileProvider: _Tiles(), simulation: true)));
    await tester.pumpAndSettle();
    final prepare = find.byKey(const Key('workday-prepare-route'));
    await tester.ensureVisible(prepare);
    await tester.tap(prepare);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('route-accept-optimization')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PendingPackagesButton));
    await tester.pumpAndSettle();
    // The network name of the operator, never «pick-up».
    final point = find.byKey(const ValueKey('pending-point-2'));
    expect(find.descendant(of: point, matching: find.text('ParcelShop')), findsOneWidget);
    expect(find.text('No entregado · Reintento pendiente'), findsNothing);
    await tester.tap(point);
    await tester.pumpAndSettle();
    final job = store.jobs[1];
    expect(job['status'], 'delivered_point');
    expect(job['resolved'], isTrue);
    expect(job['pickupNetwork'], 'gls');
    expect(job.containsKey('tariffPending'), isFalse);
    expect(job['unitPriceMinorSnapshot'], 150); // the GLS delivery tariff
    expect(job['carrierId'], gls);
    expect(find.byKey(const ValueKey('pending-identity-2')), findsNothing);
    // Danny, 05-12-2026: «Reintentar» only marks it (a second touch undoes
    // it); closing the list puts the marked ones back in the route and asks
    // once whether to optimise.
    await tester.tap(find.byKey(const ValueKey('retry-job-3')));
    await tester.pumpAndSettle();
    expect(find.text('Vuelve a la ruta ✓'), findsOneWidget);
    expect(find.text('¿Deseas optimizar?'), findsNothing);
    expect(store.jobs[2]['status'], isNot('pending'));
    await tester.tap(find.byKey(const ValueKey('retry-job-3')));
    await tester.pumpAndSettle();
    expect(find.text('Vuelve a la ruta ✓'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('retry-job-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pending-queue-close')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(store.jobs[2]['status'], 'pending');
    expect(find.text('¿Deseas optimizar?'), findsOneWidget);
    expect(find.text('1 paquete vuelve a la ruta'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RB-RUTA-042: portals on foot are proposed, shown together and can be ungrouped', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    Map<String, dynamic> portal(int id, int n, {String street = 'Ulzama'}) => {..._job(id, 'ADDRESS:ES:31610:villava:${street.toUpperCase()}|$n'),
      'address': 'Calle $street $n', 'fixture': true};
    final store = WorkspaceStore(memoryOnly: true)
      ..setup = {'workRouteId': 'FLOW-WALK', 'role': 'owner'}
      ..shiftStarted = true
      ..jobs = [portal(1, 1), portal(2, 3), portal(3, 5), portal(4, 40, street: 'Mayor')];
    addTearDown(store.dispose);
    await tester.pumpWidget(_app(WorkdayScreen(store: store, database: database,
      engine: _Engine(database), mapTileProvider: _Tiles(), simulation: true)));
    await tester.pumpAndSettle();
    final prepare = find.byKey(const Key('workday-prepare-route'));
    await tester.ensureVisible(prepare);
    await tester.tap(prepare);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(find.text('3 portales a pie en 1 parada'), findsOneWidget);
    await tester.tap(find.byKey(const Key('route-accept-optimization')));
    await tester.pumpAndSettle();
    final summary = tester.widget<NextStopSummary>(find.byType(NextStopSummary));
    expect(summary.jobs.length, 3);
    // Danny, 05-12-2026: the heading says so; the portals and where to park.
    expect(find.textContaining('Entregas agrupadas'), findsOneWidget);
    expect(find.textContaining('3 paquetes en portal 1, 3, 5\nAparca cerca del 3'), findsOneWidget);
    // Each package card takes its portal out, or puts it back, in one touch.
    await tester.tap(find.byKey(const Key('next-stop-open-packages')).first);
    await tester.pumpAndSettle();
    final walk5 = find.byKey(const ValueKey('parcel-walk-3'));
    // The sheet runs past the test screen: the button is pressed directly.
    void press() => tester.widget<ButtonStyleButton>(walk5).onPressed!();
    expect(find.descendant(of: walk5, matching: find.text('Desagrupar')), findsOneWidget);
    press();
    await tester.pumpAndSettle();
    expect(store.walkOff, {'ADDRESS:ES:31610:villava:ULZAMA|5'});
    expect(find.descendant(of: walk5, matching: find.text('Agrupar')), findsOneWidget);
    press();
    await tester.pumpAndSettle();
    expect(store.walkOff, isEmpty);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    // «Desagrupar» on the sheet takes all the portals out at once.
    await tester.tap(find.byKey(const Key('next-stop-ungroup')));
    await tester.pumpAndSettle();
    expect(store.walkOff, hasLength(3));
    expect(tester.widget<NextStopSummary>(find.byType(NextStopSummary)).jobs.length, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Danny 05-12-2026: cards from the parking portal; the last of a group keeps its colour', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    Map<String, dynamic> portal(int id, int n) => {..._job(id, 'ADDRESS:ES:31610:villava:ULZAMA|$n'),
      'address': 'Calle Ulzama $n', 'fixture': true};
    final store = WorkspaceStore(memoryOnly: true)
      ..setup = {'workRouteId': 'FLOW-WALK-ORDER', 'role': 'owner'}
      ..shiftStarted = true
      ..jobs = [portal(1, 1), portal(2, 3), portal(3, 5)];
    addTearDown(store.dispose);
    await tester.pumpWidget(_app(WorkdayScreen(store: store, database: database,
      engine: _Engine(database), mapTileProvider: _Tiles(), simulation: true)));
    await tester.pumpAndSettle();
    final prepare = find.byKey(const Key('workday-prepare-route'));
    await tester.ensureVisible(prepare);
    await tester.tap(prepare);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('route-accept-optimization')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('next-stop-open-packages')).first);
    await tester.pumpAndSettle();
    // Park near the 3 (no position yet): 3 first, then 1 and 5.
    double top(int id) => tester.getTopLeft(find.byKey(ValueKey('parcel-actions-$id'))).dy;
    expect(top(2), lessThan(top(1)));
    expect(top(1), lessThan(top(3)));
    Color border(int id) {
      final box = tester.widgetList<Container>(find.descendant(
          of: find.byKey(ValueKey('parcel-actions-$id')), matching: find.byType(Container)))
          .map((c) => c.decoration).whereType<BoxDecoration>()
          .firstWhere((d) => d.border != null);
      return (box.border! as Border).top.color;
    }
    final walk = RiderBizPalette.walk(tester.element(find.byKey(const ValueKey('parcel-actions-3'))));
    expect(border(3), walk);
    for (final id in [2, 1]) {
      tester.widget<ButtonStyleButton>(find.byKey(ValueKey('deliver-job-$id'))).onPressed!();
      await tester.pumpAndSettle();
      final confirm = find.text('Confirmar');
      if (confirm.evaluate().isNotEmpty) {
        await tester.tap(confirm);
        await tester.pumpAndSettle();
      }
    }
    expect(store.jobs.where((j) => j['status'] == 'pending'), hasLength(1));
    // Alone, the 5 keeps the group colour until it is resolved.
    expect(border(3), walk);
    expect(tester.takeException(), isNull);
  });

  Future<WorkspaceStore> openFloors(WidgetTester tester, String route) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    Map<String, dynamic> at(int id, String floor) => {..._job(id, 'ADDRESS:ES:31610:villava:ULZAMA|3'),
      'address': 'Calle Ulzama 3, $floor', 'fixture': true};
    final store = WorkspaceStore(memoryOnly: true)
      ..setup = {'workRouteId': route, 'role': 'owner'}
      ..shiftStarted = true
      ..jobs = [at(1, '3º B'), at(2, '1º A'), at(3, '3º B')];
    addTearDown(store.dispose);
    await tester.pumpWidget(_app(WorkdayScreen(store: store, database: database,
      engine: _Engine(database), mapTileProvider: _Tiles(), simulation: true)));
    await tester.pumpAndSettle();
    final prepare = find.byKey(const Key('workday-prepare-route'));
    await tester.ensureVisible(prepare);
    await tester.tap(prepare);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('route-accept-optimization')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('next-stop-open-packages')).first);
    await tester.pumpAndSettle();
    return store;
  }

  testWidgets('Danny 05-12-2026: one card per floor and «Confirmar todas las entregas»', (tester) async {
    final store = await openFloors(tester, 'FLOW-FLOORS');
    // 3º B: one card for its 2 packages; 1º A: its own card.
    expect(find.byKey(const ValueKey('parcel-actions-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('parcel-actions-3')), findsNothing);
    expect(find.byKey(const ValueKey('parcel-actions-2')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('parcel-place-1'))).data, endsWith('3º B · 2 paquetes'));
    final all = find.byKey(const Key('deliver-stop-all'));
    expect(find.descendant(of: all, matching: find.text('Confirmar todas las entregas (3)')), findsOneWidget);
    tester.widget<ButtonStyleButton>(all).onPressed!();
    await tester.pumpAndSettle();
    expect(find.text('¿Confirmar 3 entregas?'), findsOneWidget);
    expect(find.textContaining('1 en 1º A'), findsOneWidget);
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    // Each package saved on its own: the three are paid.
    expect(store.jobs.map((j) => j['status']), everyElement('delivered'));
    expect(find.byType(ParcelDetailsSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Danny 05-12-2026: «No entregados» on a floor card sends both to pending', (tester) async {
    final store = await openFloors(tester, 'FLOW-FLOORS-FAIL');
    tester.widget<ButtonStyleButton>(find.byKey(const ValueKey('fail-job-1'))).onPressed!();
    await tester.pumpAndSettle();
    expect(find.text('¿2 entregas no efectuadas?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-parcel-result')));
    await tester.pumpAndSettle();
    expect([for (final j in store.jobs) j['status']], ['absent', 'pending', 'absent']);
    expect(find.byKey(const ValueKey('parcel-actions-2')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the operator of a mixed stop sits top right, larger than the action', (tester) async {
    await tester.pumpWidget(_app(Scaffold(body: ListView(children: [
      ParcelActionCard(job: {..._job(2, 'S1'), 'kind': 'pickup', 'visibleBrand': 'GLS · elegido'},
        showOperator: true, observations: const SizedBox(),
        onResult: (_, _) async => true, onHandled: () {}),
      ParcelActionCard(job: {..._job(3, 'S1'), 'visibleBrand': 'GLS'},
        showOperator: false, observations: const SizedBox(),
        onResult: (_, _) async => true, onHandled: () {}),
    ]))));
    await tester.pumpAndSettle();
    final action = tester.getRect(find.byKey(const ValueKey('parcel-action-2')));
    final operator = tester.getRect(find.byKey(const ValueKey('parcel-operator-2')));
    expect(operator.left, greaterThan(action.right));
    // Its last letter ends at the right edge of the card, in line with the
    // right button, not in the middle of the row.
    final text = tester.renderObject<RenderParagraph>(find.descendant(
        of: find.byKey(const ValueKey('parcel-operator-2')), matching: find.byType(RichText)));
    final glyphs = text.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 3));
    final button = tester.getRect(find.byKey(const ValueKey('fail-job-2')));
    expect(operator.left + glyphs.last.right, closeTo(button.right, 1));
    expect(operator.top, closeTo(action.top, 4));
    expect(find.text('GLS'), findsOneWidget); // «· elegido» never on the card
    expect(find.text('Recogida'), findsOneWidget);
    expect(find.byKey(const ValueKey('parcel-operator-3')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
