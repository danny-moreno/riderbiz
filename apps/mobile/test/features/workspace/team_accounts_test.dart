import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_scenario.dart';
import 'package:riderbiz_mobile/features/workspace/accounts_snapshot.dart';
import 'package:riderbiz_mobile/features/workspace/team_accounts.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

WorkspaceStore teamStore({bool simulation = true, bool employee = false}) =>
  WorkspaceStore(memoryOnly: true, isSimulation: simulation)
    ..name = 'Administrador'
    ..setup = {...SimulationScenario.configuration(DateTime(2026, 11, 11, 16)),
      'role': employee ? 'employee' : 'owner'};

void main() {
  test('vehicle assignment is bound to member ID and never borrowed from administrator', () {
    final store = teamStore(); addTearDown(store.dispose);
    final worker = (store.setup['simulationWorkers'] as List).single as Map;
    worker['vehicle'] = {'id': 'V1', 'name': 'Peugeot Partner', 'plate': '0000 RBT'};
    (store.setup['simulationWorkers'] as List).add({'id': 'OTHER', 'name': worker['name']});
    store.setup['vehicle'] = {'name': 'Privada del administrador', 'plate': 'PRIVATE'};
    final members = TeamAccounts.read(store).members;
    expect(members.first.vehicleName, 'Peugeot Partner'); expect(members.first.vehiclePlate, '0000 RBT');
    expect(members.last.vehicleName, isNull); expect(members.last.vehiclePlate, isNull);
    expect(members.last.received, isFalse);
    worker['vehicle'] = {'name': 'Changed later'};
    expect(members.first.vehicleName, 'Peugeot Partner');
  });

  test('team projections never expose another account local PDF references', () {
    final store = teamStore(); addTearDown(store.dispose);
    final record = (store.setup['simulationTeamAccounts'] as List).single as Map;
    final expense = (record['expenses'] as List).first as Map;
    expense['receipt'] = {'fileId': '../../other-account.pdf'};
    final projection = TeamAccounts.read(store).members.single.project(); addTearDown(projection.dispose);
    expect(projection.expenses.first.receipt, isNull);
    expect(expense.containsKey('receipt'), isTrue);
  });

  test('linked member uses its own exact accounts without borrowing administrator operations', () {
    final store = teamStore(); addTearDown(store.dispose);
    final before = jsonEncode(store.setup);
    final member = TeamAccounts.read(store).members.single;
    final projection = member.project(); addTearDown(projection.dispose);
    final range = AccountsRange(AccountsPeriod.day, DateTime(2026, 11, 11));
    final data = AccountsSnapshot.read(projection, range, employee: false);
    expect(member.id, 'SIM-PAT'); expect(member.received, isTrue);
    expect(projection.name, 'Pat · trabajador de prueba');
    expect(data.income, 220); expect(data.spending, 30); expect(data.result, 190);
    expect(AccountsSnapshot.read(store, range, employee: false).income, 0);
    expect(jsonEncode(store.setup), before);
  });

  test('membership IDs exclude unlinked records and same-name accounts stay separate', () {
    final store = teamStore(); addTearDown(store.dispose);
    store.setup['simulationWorkers'] = [
      {'id': 'SIM-PAT', 'name': 'Pat'}, {'id': 'ANOTHER-PAT', 'name': 'Pat'},
    ];
    store.setup['simulationTeamAccounts'] = [
      SimulationScenario.teamAccount(DateTime(2026, 11, 11)),
      {...SimulationScenario.teamAccount(DateTime(2026, 11, 11)), 'memberId': 'UNLINKED'},
    ];
    final members = TeamAccounts.read(store).members;
    expect(members, hasLength(2));
    expect(members.first.received, isTrue);
    expect(members.last.received, isFalse);
    final projection = members.last.project(); addTearDown(projection.dispose);
    expect(projection.jobs, isEmpty); expect(projection.expenses, isEmpty);
  });

  test('real and employee accounts cannot consume simulation team data', () {
    for (final entry in [(false, false), (true, true)]) {
      final store = teamStore(simulation: entry.$1, employee: entry.$2); addTearDown(store.dispose);
      final team = TeamAccounts.read(store);
      expect(team.available, isFalse); expect(team.members, isEmpty);
    }
  });

  test('latest received snapshot replaces earlier data instead of summing it twice', () {
    final store = teamStore(); addTearDown(store.dispose);
    final first = SimulationScenario.teamAccount(DateTime(2026, 11, 10));
    final latest = SimulationScenario.teamAccount(DateTime(2026, 11, 11));
    store.setup['simulationTeamAccounts'] = [latest, first];
    final projection = TeamAccounts.read(store).members.single.project(); addTearDown(projection.dispose);
    final data = AccountsSnapshot.read(projection,
      AccountsRange(AccountsPeriod.day, DateTime(2026, 11, 11)), employee: false);
    expect(data.income, 220);
    expect(projection.workdayClosures, hasLength(2));
  });

  test('worker private expenses are excluded from detail and its saved reports', () {
    final store = teamStore(); addTearDown(store.dispose);
    final record = (store.setup['simulationTeamAccounts'] as List).single as Map;
    final private = WorkExpense(id: 'PRIVATE', minor: 90000, category: 'Privado',
      ownerOnly: true, date: DateTime(2026, 11, 11)).toJson();
    (record['expenses'] as List).add(private);
    final closure = (record['closures'] as List).first as Map;
    (closure['expenses'] as List).add(private);
    final projection = TeamAccounts.read(store).members.single.project(); addTearDown(projection.dispose);
    expect(projection.expenses.any((e) => e.ownerOnly), isFalse);
    expect((projection.workdayClosures.first['expenses'] as List).any((e) => e['ownerOnly'] == true), isFalse);
    expect(projection.workdayClosures.first['expensesMinor'], 30);
    expect((record['expenses'] as List).any((e) => e['ownerOnly'] == true), isTrue);
  });

  test('memory projections are deeply isolated from other views and stored snapshots', () {
    final store = teamStore(); addTearDown(store.dispose);
    final before = jsonEncode(store.setup);
    final member = TeamAccounts.read(store).members.single;
    final first = member.project(), second = member.project();
    addTearDown(first.dispose); addTearDown(second.dispose);
    (first.workloadHistory.first['jobs'] as List).first['unitPriceMinorSnapshot'] = 90000;
    first.jobs.clear(); first.expenses.clear();
    expect(second.jobs, hasLength(2));
    expect((second.workloadHistory.first['jobs'] as List).first['unitPriceMinorSnapshot'], 140);
    expect(jsonEncode(store.setup), before);
  });

  test('member currencies remain separate in its own period snapshot', () {
    final store = teamStore(); addTearDown(store.dispose);
    final record = (store.setup['simulationTeamAccounts'] as List).single as Map;
    (record['jobs'] as List).first['currencySnapshot'] = 'USD';
    final projection = TeamAccounts.read(store).members.single.project(); addTearDown(projection.dispose);
    final data = AccountsSnapshot.read(projection,
      AccountsRange(AccountsPeriod.day, DateTime(2026, 11, 11)), employee: false);
    expect(data.incomeByCurrency, {'USD': 125, 'EUR': 95});
    expect(data.result, 65);
  });
}
