import 'package:riderbiz_mobile/data/local/capture_assignment_database.dart' show CaptureAssignmentDatabase, CaptureParcel;
import 'package:riderbiz_mobile/features/workspace/approved_ocr_capture.dart';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart' show RiderBizDatabase;
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_port.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_route_engine.dart';
import 'package:riderbiz_mobile/features/workspace/accounts_balance_chart.dart';
import 'package:riderbiz_mobile/features/workspace/accounts_snapshot.dart';
import 'package:riderbiz_mobile/features/workspace/location_delivery.dart';
import 'package:riderbiz_mobile/features/workspace/reading_operator_selector.dart';
import 'package:riderbiz_mobile/features/workspace/workday_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_more_menu.dart';

void main() {
  const start = RouteCoordinate(latitude: 42.8125, longitude: -1.6458);

  test('a proposal leaves the accepted route intact until explicit acceptance', () async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    final store = WorkspaceStore(memoryOnly: true, isSimulation: true);
    addTearDown(db.close); addTearDown(store.dispose);
    await store.replaceWorkload(fiftyPackageFixture(), 'PROPOSAL');
    final engine = SimulationRouteEngine(database: db);
    final signal = RouteOptimizationCancellationSignal();
    final proposal = await engine.propose(store, start, signal);
    expect(await engine.load(store), isNull);
    expect(proposal.estimatedFinish.toUtc().difference(proposal.departureAt),
      proposal.snapshot.metrics.travelDuration + proposal.snapshot.metrics.serviceDuration);
    final accepted = await proposal.accept(signal);
    expect((await engine.load(store))!.stopOrder, accepted.stopOrder);
    final before = (await engine.load(store))!;
    final ignored = await engine.propose(store, start, RouteOptimizationCancellationSignal());
    await store.setDeliveryMode('location');
    expect((await engine.load(store))!.acceptedAt, before.acceptedAt);
    expect(ignored.snapshot.stopOrder, before.stopOrder);
    expect(store.deliveryByLocation, isTrue);
  });

  test('stale or cancelled proposals cannot replace an accepted route', () async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    final store = WorkspaceStore(memoryOnly: true, isSimulation: true);
    addTearDown(db.close); addTearDown(store.dispose);
    await store.replaceWorkload(fiftyPackageFixture(), 'STALE');
    final engine = SimulationRouteEngine(database: db);
    final accepted = await engine.optimize(store, start, RouteOptimizationCancellationSignal());
    final signal = RouteOptimizationCancellationSignal();
    final proposal = await engine.propose(store, start, signal);
    await store.saveJobs([for (final job in store.jobs)
      {...job, if (job['id'] == store.jobs.first['id']) 'serviceSeconds': 120}]);
    await expectLater(proposal.accept(signal), throwsA(isA<RouteOptimizationFailure>()));
    expect((await engine.load(store))!.acceptedAt, accepted.acceptedAt);
    final cancelled = RouteOptimizationCancellationSignal();
    final next = await engine.propose(store, start, cancelled);
    cancelled.cancel();
    await expectLater(next.accept(cancelled), throwsA(isA<RouteOptimizationFailure>()));
    expect((await engine.load(store))!.acceptedAt, accepted.acceptedAt);
  });

  test('capture binding survives a switch, retry, restart and queued persistence', () async {
    String? persisted;
    final store = WorkspaceStore(writeData: (raw) async { persisted = raw; }, readData: () async => persisted);
    addTearDown(store.dispose);
    await store.selectReadingOperator('A', 'Operador A');
    final capture = store.bindCaptureOperator('parcel-1');
    final switchOperator = store.selectReadingOperator('B', 'Operador B');
    await Future.wait([capture, switchOperator]);
    await store.bindCaptureOperator('parcel-1');
    await store.bindCaptureOperator('parcel-2');
    expect(store.captureOperator('parcel-1')['carrierId'], 'A');
    expect(store.captureOperator('parcel-2')['carrierId'], 'B');
    final restored = WorkspaceStore(readData: () async => persisted);
    addTearDown(restored.dispose);
    await restored.load();
    expect(restored.captureOperator('parcel-1')['carrierId'], 'A');
    expect(restored.readingOperatorId, 'B');
  });

  test('importing mixed-operator readings preserves their binding and prior outcomes', () async {
    final store = WorkspaceStore(memoryOnly: true);
    addTearDown(store.dispose);
    CaptureParcel parcel(String id) => CaptureParcel(id: id, loadId: 'LOAD',
      zoneId: 'Z', zoneName: 'A1', recipient: 'Destinatario', street: 'Calle Prueba',
      countryCode: 'ES', postalCode: '31001', placeId: 'P', locality: 'Pamplona',
      province: null, visibleBrandId: 'brand', visibleBrandName: 'Marca visible',
      addressFingerprint: id, capturedAt: DateTime(2026, 11, 15));
    await store.selectReadingOperator('A', 'Operador A');
    await store.bindCaptureOperator('1');
    await store.selectReadingOperator('B', 'Operador B');
    await store.bindCaptureOperator('2');
    await importConfirmedCaptures(store, [parcel('1'), parcel('2')], 'LOAD');
    expect(store.jobs.first['carrierId'], 'A');
    expect(store.jobs.last['carrierId'], 'B');
    expect(store.jobs.first['visibleBrand'], 'Marca visible');
    await store.saveJobs([for (final job in store.jobs)
      {...job, if (job['captureId'] == '1') 'status': 'delivered'}]);
    await store.selectReadingOperator('C', 'Operador C');
    await importConfirmedCaptures(store, [parcel('1'), parcel('2')], 'LOAD');
    expect(store.jobs.first['status'], 'delivered');
    expect(store.jobs.first['carrierId'], 'A');
    expect(store.jobs.last['carrierId'], 'B');
  });

  test('preparation reads the active SQLite load before import, including kind after restart', () async {
    final db = CaptureAssignmentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = WorkspaceStore(memoryOnly: true);
    addTearDown(store.dispose);
    await store.selectReadingOperator('a', 'Amazon');
    await store.bindCaptureOperator('a');
    final token = store.beginPickupCapture();
    await store.bindCaptureOperator('b');
    store.endPickupCapture(token);
    await db.customStatement("INSERT INTO capture_loads VALUES ('L',1,1)");
    await db.customStatement("INSERT INTO capture_zones VALUES ('Z','A',1)");
    for (final id in ['a','b']) {
      await db.into(db.captureParcels).insert(CaptureParcel(id:id, loadId:'L',
        zoneId:'Z',zoneName:'A',recipient:'Ejemplo',street:'Calle Mayor 2',countryCode:'ES',
        postalCode:'31610',placeId:'1',locality:'Villava',province:null,visibleBrandId:'amazon',
        visibleBrandName:'Amazon',addressFingerprint:id,capturedAt:DateTime(2026)));
    }
    expect(store.jobs,isEmpty);
    final active = await db.watchActiveParcels().first;
    final jobs = preparationCaptureJobs(store, active);
    expect(jobs.map((j) => j['kind']), unorderedEquals(['pickup','delivery']));
    await importConfirmedCaptures(store,active,'L');
    expect(preparationCaptureJobs(store, active), hasLength(2));
    await db.retireClosedLoad({'OCR-LOAD-another'});
    expect(await db.watchActiveParcels().first, hasLength(2));
    await db.retireClosedLoad({'OCR-LOAD-L'});
    expect(await db.watchActiveParcels().first, isEmpty);
  });

  testWidgets('declining opens location delivery without accepting a candidate', (tester) async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    final store = WorkspaceStore(memoryOnly: true, isSimulation: true);
    addTearDown(db.close); addTearDown(store.dispose);
    await store.replaceWorkload([{
      'id': 1, 'stop': 'S1', 'kind': 'delivery', 'status': 'pending',
      'fixture': true, 'lat': start.latitude, 'lon': start.longitude,
      'address': 'Calle de Prueba', 'zone': 'A1',
    }], 'LOCATION-DECISION');
    final engine = SimulationRouteEngine(database: db);
    await tester.pumpWidget(MaterialApp(home: WorkdayScreen(
      store: store, database: db, engine: engine, simulation: true)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workday-prepare-route')));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(find.text('¿Deseas optimizar?'), findsOneWidget);
    expect(await engine.load(store), isNull);
    await tester.tap(find.byKey(const Key('route-decline-optimization')));
    await tester.pumpAndSettle();
    expect(find.text('Paquetes en tu ubicación'), findsOneWidget);
    expect(find.byKey(const ValueKey('deliver-job-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('fail-job-1')), findsOneWidget);
    expect(store.jobs.single['status'], 'pending');
    expect(await engine.load(store), isNull);
    expect(store.deliveryByLocation, isTrue);
    await tester.pumpWidget(const SizedBox()); await tester.pumpAndSettle();
  });

  test('a failed operator binding blocks the capture and can retry without reassignment', () async {
    var fail = false;
    final store = WorkspaceStore(readData: () async => null,
      writeData: (_) async { if (fail) throw StateError('disk'); });
    addTearDown(store.dispose);
    await store.selectReadingOperator('A', 'Operador A');
    fail = true;
    await expectLater(store.bindCaptureOperator('parcel'), throwsStateError);
    expect(store.captureOperator('parcel'), isEmpty);
    fail = false;
    await store.bindCaptureOperator('parcel');
    expect(store.captureOperator('parcel')['carrierId'], 'A');
  });

  test('location selects only nearby pending verified stops without completing any package', () {
    final at = DateTime(2026, 11, 15, 12);
    final jobs = [
      {'id': 'near', 'stop': 'S1', 'status': 'pending', 'coordinatesVerified': true,
       'lat': 42.8125, 'lon': -1.6458},
      {'id': 'far', 'stop': 'S2', 'status': 'pending', 'coordinatesVerified': true,
       'lat': 42.9, 'lon': -1.7},
    ];
    final before = jsonEncode(jobs);
    expect(stopAtLocation(jobs, start, observedAt: at, accuracy: 5, now: at), 'S1');
    expect(stopAtLocation(jobs, start, observedAt: at, accuracy: 100, now: at), isNull);
    expect(stopAtLocation(jobs, start, observedAt: at, accuracy: 5,
      now: at.add(const Duration(seconds: 31))), isNull);
    expect(jsonEncode(jobs), before);
    jobs.first['status'] = 'delivered';
    expect(stopAtLocation(jobs, start, observedAt: at, accuracy: 5, now: at), isNull);
  });

  test('the delivery mode belongs to the current workload only', () async {
    final store = WorkspaceStore(memoryOnly: true);
    addTearDown(store.dispose);
    await store.replaceWorkload([], 'A');
    await store.setDeliveryMode('location');
    expect(store.deliveryByLocation, isTrue);
    await store.replaceWorkload([], 'B');
    expect(store.deliveryByLocation, isFalse);
  });

  test('chart totals reconcile with accounts and never convert foreign currencies', () {
    final date = DateTime(2026, 11, 15);
    final store = WorkspaceStore(memoryOnly: true)..setup = {'workRouteId': 'FINANCE'}
      ..jobs = [
        {'id': 1, 'kind': 'delivery', 'status': 'delivered',
         'completedAt': date.toIso8601String(), 'carrierId': 'A', 'carrierName': 'A',
         'tariffId': 'T', 'tariffVersionSnapshot': 1,
         'unitPriceMinorSnapshot': 350, 'currencySnapshot': 'EUR'},
        {'id': 2, 'kind': 'delivery', 'status': 'delivered',
         'completedAt': date.toIso8601String(), 'carrierId': 'A', 'carrierName': 'A',
         'tariffId': 'T2', 'tariffVersionSnapshot': 1,
         'unitPriceMinorSnapshot': 9000, 'currencySnapshot': 'USD'},
      ]
      ..expenses = [WorkExpense(id: 'E', minor: 150, category: 'Otros', date: date)];
    addTearDown(store.dispose);
    final range = AccountsRange(AccountsPeriod.week, date);
    final data = AccountsSnapshot.read(store, range, employee: false);
    final points = accountsBalancePoints(store, range, employee: false);
    expect(points.fold<int>(0, (sum, p) => sum + p.income), data.income);
    expect(points.fold<int>(0, (sum, p) => sum + p.spending), data.spending);
    expect(points.fold<int>(0, (sum, p) => sum + p.balance), 200);
  });

  testWidgets('only multi-operator accounts show the selector', (tester) async {
    Widget selector(List<({String id, String name})> operators) => MaterialApp(
      home: Scaffold(body: ReadingOperatorSelector(operators: operators,
        selectedId: 'A', onChanged: (_) {})));
    await tester.pumpWidget(selector([(id: 'A', name: 'A')]));
    expect(find.byType(DropdownButton<String>), findsNothing);
    await tester.pumpWidget(selector([(id: 'A', name: 'A'), (id: 'B', name: 'B')]));
    expect(find.byType(DropdownButton<String>), findsOneWidget);
  });

  testWidgets('contextual More ends with settings and dispatches the real action', (tester) async {
    var settings = 0;
    await tester.pumpWidget(MaterialApp(home: RiderBizWorkspaceActions(
      onSettings: () => settings++, onSection: (_) {},
      child: Scaffold(appBar: AppBar(actions: [RiderBizMoreMenu(items: [
        PopupMenuItem(value: () {}, child: const Text('Acción secundaria')),
      ])])))));
    await tester.tap(find.byTooltip('Más')); await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Ajustes')).top,
      greaterThan(tester.getRect(find.text('Acción secundaria')).bottom));
    await tester.tap(find.text('Ajustes')); await tester.pumpAndSettle();
    expect(settings, 1);
  });
}
