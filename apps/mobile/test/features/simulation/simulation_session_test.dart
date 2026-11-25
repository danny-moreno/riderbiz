import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart'
    show RiderBizDatabase;
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';
import 'package:riderbiz_mobile/features/daily_session/synthetic_daily_session_service.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_port.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_route_engine.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_scenario.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_session.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_team.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_finance.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

void main() {
  final month = DateTime(2026, 11, 20, 12);
  late RiderBizDatabase db;
  setUp(() => db = RiderBizDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  test('legacy fleet metadata is added once without resetting work, money or prior assignments', () async {
    final store = WorkspaceStore(memoryOnly: true, isSimulation: true)
      ..name = 'Administrador' ..setup = SimulationScenario.configuration(month)
      ..jobs = SimulationScenario.workload() ..expenses = SimulationScenario.expenses(month);
    addTearDown(store.dispose);
    store.setup.remove('simulationFleetVersion');
    ((store.setup['simulationWorkers'] as List).first as Map).remove('vehicle');
    final jobs = jsonEncode(store.jobs), expenses = jsonEncode(store.expenses.map((e) => e.toJson()).toList());
    final accounts = jsonEncode(store.setup['simulationTeamAccounts']);
    final route = store.workdayId;
    await SimulationSession(store, db).load();
    expect((store.setup['simulationWorkers'] as List).first['vehicle'], SimulationScenario.teamVehicle);
    final saved = jsonEncode(store.setup);
    await SimulationSession(store, db).load();
    expect(jsonEncode(store.setup), saved);
    expect(jsonEncode(store.jobs), jobs); expect(store.workdayId, route);
    expect(jsonEncode(store.expenses.map((e) => e.toJson()).toList()), expenses);
    expect(jsonEncode(store.setup['simulationTeamAccounts']), accounts);
    store.setup.remove('simulationFleetVersion');
    ((store.setup['simulationWorkers'] as List).first as Map)['vehicle'] = {'id': 'CUSTOM', 'name': 'Mi furgoneta', 'plate': 'TEST'};
    await SimulationSession(store, db).load();
    expect((store.setup['simulationWorkers'] as List).first['vehicle']['id'], 'CUSTOM');
  });

  test('legacy simulation adds team account data once without reseeding the workday', () async {
    final store = WorkspaceStore(memoryOnly: true, isSimulation: true)
      ..name = 'Administrador'
      ..setup = SimulationScenario.configuration(month)
      ..jobs = SimulationScenario.workload();
    addTearDown(store.dispose);
    store.setup.remove('simulationTeamAccounts');
    final jobs = jsonEncode(store.jobs);
    final id = store.workdayId;
    await SimulationSession(store, db).load();
    final received = jsonEncode(store.setup['simulationTeamAccounts']);
    await SimulationSession(store, db).load();
    expect(jsonEncode(store.setup['simulationTeamAccounts']), received);
    expect(jsonEncode(store.jobs), jobs); expect(store.workdayId, id);
    expect(store.setup['simulationWorkers'] as List, hasLength(1));
  });

  test(
    'scenario has 40 deliveries, 10 pickups, four zones and unique parcels',
    () {
      final jobs = SimulationScenario.workload();
      expect(jobs, hasLength(50));
      expect(jobs.map((j) => j['id']).toSet(), hasLength(50));
      expect(jobs.where((j) => j['kind'] == 'delivery'), hasLength(40));
      expect(jobs.where((j) => j['kind'] == 'pickup'), hasLength(10));
      expect(jobs.map((j) => j['zone']).toSet(), hasLength(4));
      expect(jobs.every((j) => j['fixture'] == true), isTrue);
      expect(SimulationScenario.zones.every((z) => z['w'] == .29), isTrue);
    },
  );

  test('real and simulation use different persistent namespaces and real reset is refused', () async {
    final real = WorkspaceStore(memoryOnly: true);
    final demo = WorkspaceStore(memoryOnly: true, isSimulation: true);
    addTearDown(real.dispose);
    addTearDown(demo.dispose);
    expect(real.persistenceKey, WorkspaceStore.storageKey);
    expect(demo.persistenceKey, isNot(real.persistenceKey));
    expect(
      SimulationSession.databaseName,
      isNot(SyntheticDailySessionService.databaseName),
    );
    expect(() => SimulationSession(real, db), throwsArgumentError);
    expect(
      () => real.resetSimulation(
        configuration: {},
        scenarioZones: [],
        scenarioJobs: [],
        history: [],
        scenarioExpenses: [],
      ),
      throwsStateError,
    );
    expect(await db.select(db.logisticsOperators).get(), isEmpty);
  });

  test('demo finance includes example history while a real account rejects the same fixtures', () async {
    final demo = WorkspaceStore(memoryOnly: true, isSimulation: true);
    final real = WorkspaceStore(memoryOnly: true);
    addTearDown(demo.dispose);
    addTearDown(real.dispose);
    await SimulationSession(demo, db).reset(at: month);
    final finance = await WorkspaceFinance.load(db, demo, month);
    expect(finance.income, 4545);
    expect(finance.spending, 4000);
    expect(finance.completed, 36);
    expect(finance.pending, 50);
    expect(finance.unpriced, 0);
    expect(finance.csv(employee: false), contains('"Recogida"'));
    real.workloadHistory = demo.workloadHistory;
    real.jobs = demo.jobs;
    final actual = await WorkspaceFinance.load(db, real, month);
    expect(actual.income, 0);
    expect(actual.completed, 0);
    expect(finance.csv(employee: true), contains('"Servicios completados"'));
    expect(finance.csv(employee: true), isNot(contains('4545')));
    await demo.addExpense(
      WorkExpense(
        id: 'subscription',
        minor: 1999,
        category: 'Suscripción',
        date: month,
        ownerOnly: true,
      ),
    );
    expect((await WorkspaceFinance.load(db, demo, month)).spending, 5999);
    await demo.saveSetup({...demo.setup, 'role': 'employee'});
    expect((await WorkspaceFinance.load(db, demo, month)).spending, 4000);
    await SimulationSession(demo, db).sendWorkSummary();
    expect(
      (demo.setup['simulationReports'] as List).single['expensesMinor'],
      4000,
    );
  });

  test(
    'delivery and pickup snapshots update demo totals exactly once',
    () async {
      final demo = WorkspaceStore(memoryOnly: true, isSimulation: true);
      addTearDown(demo.dispose);
      await SimulationSession(demo, db).reset(at: month);
      final jobs = demo.jobs.map((j) => Map<String, dynamic>.from(j)).toList();
      for (final id in [1, 41]) {
        final job = jobs.firstWhere((j) => j['id'] == id);
        job.addAll({
          'status': id == 1 ? 'delivered' : 'collected',
          'completedAt': month.toIso8601String(),
          'tariffId': 'SIM-TARIFF-0',
          'tariffVersionSnapshot': 1,
          'unitPriceMinorSnapshot': id == 1 ? 125 : 95,
          'currencySnapshot': 'EUR',
        });
      }
      await demo.saveJobs(jobs);
      expect((await WorkspaceFinance.load(db, demo, month)).income, 4765);
      await demo.saveJobs(jobs);
      expect((await WorkspaceFinance.load(db, demo, month)).income, 4765);
      expect((await WorkspaceFinance.load(db, demo, month)).completed, 38);
    },
  );

  test('saved jobs, expenses, geometry and summaries survive reopening without reseeding', () async {
    String? raw;
    WorkspaceStore open() => WorkspaceStore(
      isSimulation: true,
      readData: () async => raw,
      writeData: (value) async => raw = value,
    );
    final first = open();
    await SimulationSession(first, db).reset(at: month);
    final jobs = first.jobs.map((j) => Map<String, dynamic>.from(j)).toList();
    jobs[0]['status'] = 'failed';
    await first.saveJobs(jobs);
    await first.addExpense(
      WorkExpense(
        id: 'extra',
        minor: 123,
        category: 'Otros gastos',
        date: month,
      ),
    );
    await SimulationSession(first, db).sendWorkSummary();
    await first.flush();
    first.dispose();
    final reopened = open();
    addTearDown(reopened.dispose);
    await SimulationSession(reopened, db).load();
    expect(reopened.jobs.first['status'], 'failed');
    expect(reopened.expenses.last.minor, 123);
    expect(reopened.zones.first['x'], .04);
    expect(reopened.setup['simulationReports'] as List, hasLength(1));
    expect(await db.select(db.logisticsOperators).get(), hasLength(4));
  });

  test('reset failure rolls back the demo workspace and database', () async {
    String? raw;
    var fail = false;
    final store = WorkspaceStore(
      isSimulation: true,
      readData: () async => raw,
      writeData: (value) async {
        if (fail) throw StateError('disk failed');
        raw = value;
      },
    );
    addTearDown(store.dispose);
    final session = SimulationSession(store, db);
    await session.reset(at: month);
    final before = raw;
    final jobs = jsonEncode(store.jobs);
    fail = true;
    await expectLater(
      session.reset(at: month.add(const Duration(days: 1))),
      throwsStateError,
    );
    expect(raw, before);
    expect(jsonEncode(store.jobs), jobs);
    expect(await db.select(db.logisticsOperators).get(), hasLength(4));
  });

  test(
    'team ticket is single-use, expires and saves a local work summary',
    () async {
      final store = WorkspaceStore(memoryOnly: true, isSimulation: true);
      addTearDown(store.dispose);
      final session = SimulationSession(store, db);
      await session.reset(at: month);
      final gateway = SimulationTeamGateway(store);
      final ticket = await gateway.issueWorkerTicket();
      final preview = await gateway.previewWorker(ticket.token);
      await gateway.confirmWorker(preview.requestId);
      expect(store.setup['simulationWorkers'] as List, hasLength(2));
      await expectLater(
        gateway.confirmWorker(preview.requestId),
        throwsStateError,
      );
      final next = await gateway.issueWorkerTicket();
      await store.saveSetup({
        ...store.setup,
        'simulationTicketExpires': DateTime(2020).toIso8601String(),
      });
      await expectLater(gateway.previewWorker(next.token), throwsStateError);
      await session.sendWorkSummary();
      expect(
        (store.setup['simulationReports'] as List).single['expensesMinor'],
        4000,
      );
    },
  );

  test('concurrent confirmations consume one ticket once and concurrent reports are retained', () async {
    final store = WorkspaceStore(memoryOnly: true, isSimulation: true);
    addTearDown(store.dispose);
    final session = SimulationSession(store, db);
    await session.reset(at: month);
    final gateway = SimulationTeamGateway(store);
    final ticket = await gateway.issueWorkerTicket();
    Future<bool> confirm() async {
      try {
        await gateway.confirmWorker(ticket.token);
        return true;
      } on StateError {
        return false;
      }
    }

    final outcomes = await Future.wait([confirm(), confirm()]);
    expect(outcomes.where((success) => success), hasLength(1));
    expect(store.setup['simulationWorkers'] as List, hasLength(2));
    await Future.wait([session.sendWorkSummary(), session.sendWorkSummary()]);
    expect(store.setup['simulationReports'] as List, hasLength(2));
  });

  test(
    'offline rehearsal persists route and reoptimizes only pending stops',
    () async {
      final store = WorkspaceStore(memoryOnly: true, isSimulation: true);
      addTearDown(store.dispose);
      await SimulationSession(store, db).reset(at: month);
      final engine = SimulationRouteEngine(database: db);
      const start = RouteCoordinate(latitude: 42.8125, longitude: -1.6458);
      final first = await engine.optimize(
        store,
        start,
        RouteOptimizationCancellationSignal(),
      );
      expect(first.stopOrder, hasLength(20));
      final completedStop = first.stopOrder.first;
      await store.saveJobs([
        for (final job in store.jobs)
          {
            ...job,
            if (job['stop'] == completedStop)
              'status': job['kind'] == 'pickup' ? 'collected' : 'delivered',
          },
      ]);
      final updated = await engine.optimize(
        store,
        start,
        RouteOptimizationCancellationSignal(),
      );
      expect(updated.stopOrder, hasLength(19));
      expect(updated.stopOrder, isNot(contains(completedStop)));
      expect((await engine.load(store))!.stopOrder, updated.stopOrder);
      expect(
        await engine.geometry(store.jobs, updated.stopOrder, start),
        hasLength(20),
      );
      final cancelled = RouteOptimizationCancellationSignal()..cancel();
      await expectLater(
        engine.optimize(store, start, cancelled),
        throwsA(isA<RouteOptimizationFailure>()),
      );
      expect((await engine.load(store))!.stopOrder, updated.stopOrder);
    },
  );
}
