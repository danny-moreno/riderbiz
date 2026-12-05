import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/capture_assignment_database.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart'
    show RiderBizDatabase;
import 'package:riderbiz_mobile/features/workspace/approved_ocr_capture.dart';
import 'package:riderbiz_mobile/features/workspace/native_route_engine.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_finance.dart';
import 'package:riderbiz_mobile/features/workspace/workday_screen.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_port.dart';
import 'package:riderbiz_mobile/features/route_optimization/local_approximate_route_adapter.dart';

class TestRoutePort implements RouteOptimizationPort {
  RouteOptimizationRequest? last;
  bool fail = false, partial = false;
  @override
  String get providerId => 'fixture-unit-only';
  @override
  Future<RouteCandidate> optimize(
    RouteOptimizationRequest request, {
    RouteOptimizationCancellationSignal? cancellationSignal,
  }) async {
    last = request;
    if (fail) {
      throw const RouteOptimizationFailure(
        type: RouteOptimizationFailureType.unavailable,
        message: 'fixture failure',
      );
    }
    final order = request.plan.currentOrder.reversed.toList();
    return RouteCandidate(
      stopOrder: partial ? order.take(1).toList() : order,
      vehicleLegs: [],
      metrics: RouteMetrics(
        distanceMeters: 100,
        travelDuration: const Duration(seconds: 30),
        serviceDuration: const Duration(minutes: 1),
        calculationDuration: const Duration(milliseconds: 1),
      ),
      explanation: const OptimizationExplanation(summary: 'Unit fixture'),
    );
  }
}

CaptureParcel parcel(String id) => CaptureParcel(
  id: id,
  loadId: 'load-1',
  zoneId: 'zone-1',
  zoneName: 'A',
  recipient: 'Destinatario de prueba',
  street: 'Calle de prueba 7',
  countryCode: 'ES',
  postalCode: '31610',
  placeId: 'place-1',
  locality: 'Villava',
  province: null,
  visibleBrandId: 'dhl',
  visibleBrandName: 'DHL',
  addressFingerprint: 'address-1',
  capturedAt: DateTime.utc(2026, 11, 2),
);

void main() {
  test('confirmed OCR import is idempotent and preserves work state and coordinates', () async {
    final store = WorkspaceStore(memoryOnly: true);
    await importConfirmedCaptures(store, [parcel('p1')], 'load-1');
    // DEC-2026-008: the recipient's name never reaches the workday data.
    expect(store.jobs.single.containsKey('recipient'), isFalse);
    expect(store.jobs.single.containsKey('lat'), isFalse);
    expect(store.jobs.single.containsKey('carrierId'), isFalse);
    final next = store.jobs.map((j) => Map<String, dynamic>.from(j)).toList();
    next.single.addAll({
      'status': 'delivered',
      'lat': 42.812,
      'lon': -1.64,
      'coordinatesVerified': true,
    });
    await store.saveJobs(next);
    await importConfirmedCaptures(store, [
      parcel('p1'),
      parcel('p2'),
    ], 'load-1');
    expect(store.jobs.length, 2);
    expect(store.jobs.first['status'], 'delivered');
    expect(store.jobs.first['lat'], 42.812);
  });
  test('real captures archive fixture workload and are never mixed with fictitious parcels', () async {
    final store = WorkspaceStore(memoryOnly: true);
    await store.replaceWorkload(fiftyPackageFixture(), 'fixture');
    await importConfirmedCaptures(store, [parcel('p1')], 'load-1');
    expect(store.jobs.length, 1);
    expect(store.jobs.single['fixture'], isFalse);
    expect(store.workloadHistory.single['jobs'], hasLength(50));
  });
  test('unlocated OCR address is blocked before calling optimizer; no postcode centroid', () async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = WorkspaceStore(memoryOnly: true);
    await importConfirmedCaptures(store, [parcel('p1')], 'load-1');
    final port = TestRoutePort();
    final engine = NativeRouteEngine(database: db, adapter: port);
    await expectLater(
      engine.optimize(
        store,
        const RouteCoordinate(latitude: 42.8, longitude: -1.6),
        RouteOptimizationCancellationSignal(),
      ),
      throwsA(isA<RouteOptimizationFailure>()),
    );
    expect(port.last, isNull);
  });
  test('engine unreachable: the phone proposes an approximate order, still to be accepted', () async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = WorkspaceStore(memoryOnly: true);
    await store.replaceWorkload(fiftyPackageFixture(), 'fifty-offline');
    final port = TestRoutePort()..fail = true;
    final engine = NativeRouteEngine(database: db, adapter: port,
        fallback: const LocalApproximateRouteAdapter());
    final proposal = await engine.propose(store,
        const RouteCoordinate(latitude: 42.8125, longitude: -1.6458),
        RouteOptimizationCancellationSignal());
    expect(proposal.approximate, isTrue);
    expect(proposal.snapshot.stopOrder.toSet().length, proposal.snapshot.stopOrder.length);
    // Nothing is saved until the rider accepts (the optimisation never applies itself).
    expect(await engine.load(store), isNull);
  });
  test('adapter failure or partial solution preserves the previously accepted route', () async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = WorkspaceStore(memoryOnly: true);
    await store.replaceWorkload(fiftyPackageFixture(), 'fifty');
    final port = TestRoutePort();
    final engine = NativeRouteEngine(database: db, adapter: port);
    final linked = NativeRouteEngine(database: db, adapter: port);
    const start = RouteCoordinate(latitude: 42.8125, longitude: -1.6458);
    final accepted = await linked.optimize(
      store,
      start,
      RouteOptimizationCancellationSignal(),
    );
    port.fail = true;
    await expectLater(
      linked.optimize(store, start, RouteOptimizationCancellationSignal()),
      throwsA(isA<RouteOptimizationFailure>()),
    );
    expect((await engine.load(store))!.stopOrder, accepted.stopOrder);
    port.fail = false;
    port.partial = true;
    await expectLater(
      linked.optimize(store, start, RouteOptimizationCancellationSignal()),
      throwsA(isA<RouteOptimizationFailure>()),
    );
    expect((await linked.load(store))!.stopOrder, accepted.stopOrder);
  });
  test(
    'new native request includes pickups and only unresolved pending tasks',
    () async {
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = WorkspaceStore(memoryOnly: true);
      final jobs = fiftyPackageFixture();
      jobs.first['status'] = 'delivered';
      jobs[1]['status'] = 'absent';
      await store.replaceWorkload(jobs, 'load');
      final engine = NativeRouteEngine(database: db, adapter: TestRoutePort());
      final input = await engine.request(
        store,
        const RouteCoordinate(latitude: 42.8125, longitude: -1.6458),
      );
      expect(input.plan.tasks.length, 48);
      expect(
        input.plan.tasks.where((t) => t.type == RouteTaskType.pickup).length,
        10,
      );
      expect(input.plan.tasks.any((t) => t.id == '1' || t.id == '2'), isFalse);
      expect(input.reoptimizePendingOnly, isTrue);
    },
  );
  test('income uses completed real price snapshots and never counts fixture earnings', () async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = WorkspaceStore(memoryOnly: true);
    Map<String, dynamic> completed(
      String id,
      int amount,
      bool fixture,
      String kind,
    ) => {
      'id': id,
      'fixture': fixture,
      'kind': kind,
      'status': kind == 'pickup' ? 'collected' : 'delivered',
      'completedAt': DateTime(2026, 11, 2).toIso8601String(),
      'unitPriceMinorSnapshot': amount,
      'tariffId': 't1',
      'tariffVersionSnapshot': 1,
      'carrierId': 'op',
      'carrierName': 'Operador',
      'currencySnapshot': 'EUR',
    };
    await store.replaceWorkload([
      completed('a', 125, false, 'delivery'),
      completed('b', 225, false, 'pickup'),
      completed('fake', 999999, true, 'delivery'),
    ], 'l');
    final finance = await WorkspaceFinance.load(db, store, DateTime(2026, 11));
    expect(finance.income, 350);
    expect(finance.report.lines.length, 2);
  });
  test(
    'native bridge runs actual VROOM/OSRM with 40 deliveries and 10 pickups',
    () async {
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = WorkspaceStore(memoryOnly: true);
      await store.replaceWorkload(fiftyPackageFixture(), 'runtime-fifty');
      final engine = NativeRouteEngine(database: db);
      final accepted = await engine.optimize(
        store,
        const RouteCoordinate(latitude: 42.8125, longitude: -1.6458),
        RouteOptimizationCancellationSignal(),
      );
      expect(accepted.stopOrder.length, 20);
      expect(accepted.metrics.distanceMeters, greaterThan(0));
      final shape = await engine.geometry(
        store.jobs,
        accepted.stopOrder,
        const RouteCoordinate(latitude: 42.8125, longitude: -1.6458),
      );
      expect(shape.length, greaterThan(2));
      expect((await engine.load(store))!.stopOrder, accepted.stopOrder);
    },
    skip: !const bool.fromEnvironment('RUN_LOCAL_VROOM'),
  );
}
