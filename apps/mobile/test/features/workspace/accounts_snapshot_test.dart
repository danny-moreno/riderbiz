import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/accounts_snapshot.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

Map<String, dynamic> service(Object id, DateTime date, {String kind = 'delivery',
  String currency = 'EUR', int price = 200, int version = 1, bool fixture = false}) => {
  'id': id, 'kind': kind, 'status': kind == 'pickup' ? 'collected' : 'delivered',
  'completedAt': date.toIso8601String(), 'carrierId': 'OP-A', 'carrierName': 'Operador A',
  'tariffId': 'RATE-A', 'tariffVersionSnapshot': version, 'unitPriceMinorSnapshot': price,
  'currencySnapshot': currency, 'fixture': fixture,
};

WorkspaceStore store({bool simulation = false}) => WorkspaceStore(memoryOnly: true, isSimulation: simulation)
  ..name = 'Prueba' ..setup = {'role': 'owner', 'workRouteId': 'ACTIVE'};

void main() {
  test('day week and month use local half-open calendar boundaries and Monday weeks', () {
    final day = AccountsRange(AccountsPeriod.day, DateTime(2026, 11, 11, 15));
    final week = AccountsRange(AccountsPeriod.week, DateTime(2026, 11, 11));
    final month = AccountsRange(AccountsPeriod.month, DateTime(2026, 11, 11));
    expect(day.start, DateTime(2026, 11, 11));
    expect(day.end, DateTime(2026, 11, 12));
    expect(day.contains(DateTime(2026, 11, 11, 23, 59, 59)), isTrue);
    expect(day.contains(DateTime(2026, 11, 11, 12).toUtc()), isTrue);
    expect(day.contains(day.end), isFalse);
    expect(week.start, DateTime(2026, 11, 9));
    expect(week.end, DateTime(2026, 11, 16));
    expect(month.start, DateTime(2026, 11));
    expect(month.end, DateTime(2026, 12));
    expect(month.move(-1), DateTime(2026, 10));
    expect(month.move(1), DateTime(2026, 12));
    expect(AccountsRange(AccountsPeriod.month, DateTime(2028, 2, 29)).end, DateTime(2028, 3));
    expect(AccountsRange(AccountsPeriod.week, DateTime(2027, 1, 1)).start, DateTime(2026, 12, 28));
  });

  test('range filters completed deliveries pickups and expenses on their actual dates', () {
    final data = store(); addTearDown(data.dispose);
    data.jobs = [
      service(1, DateTime(2026, 11, 8)), service(2, DateTime(2026, 11, 9)),
      service(3, DateTime(2026, 11, 11), kind: 'pickup', price: 125),
      service(4, DateTime(2026, 11, 15, 23, 59)), service(5, DateTime(2026, 11, 16)),
      service(6, DateTime(2026, 12, 1)),
      {...service(7, DateTime(2026, 11, 11)), 'status': 'pending'},
      {...service(8, DateTime(2026, 11, 11)), 'status': 'absent', 'resolved': true},
    ];
    data.expenses = [WorkExpense(id: 'E1', minor: 25, category: 'Otros', date: DateTime(2026, 11, 11)),
      WorkExpense(id: 'E2', minor: 70, category: 'Otros', date: DateTime(2026, 11, 16))];
    AccountsSnapshot read(AccountsPeriod period) => AccountsSnapshot.read(data,
      AccountsRange(period, DateTime(2026, 11, 11)), employee: false);
    expect(read(AccountsPeriod.day).income, 125);
    expect(read(AccountsPeriod.day).result, 100);
    expect(read(AccountsPeriod.week).income, 525);
    expect(read(AccountsPeriod.week).spending, 25);
    expect(read(AccountsPeriod.month).income, 925);
    expect(read(AccountsPeriod.month).spending, 95);
    expect(read(AccountsPeriod.week).completed, 3);
  });

  test('deduplicates the same scoped parcel but retains reused IDs in other workdays', () {
    final data = store(); addTearDown(data.dispose);
    final job = service(1, DateTime(2026, 11, 11));
    data.workloadHistory = [{'id': 'OLD', 'jobs': [job]}, {'id': 'ACTIVE', 'jobs': [job]}];
    data.jobs = [job];
    final result = AccountsSnapshot.read(data, AccountsRange(AccountsPeriod.day, DateTime(2026, 11, 11)), employee: false);
    expect(result.income, 400);
    expect(result.completed, 2);
  });

  test('keeps currencies tariff versions and service kinds separate without inventing prices', () {
    final data = store(); addTearDown(data.dispose);
    data.jobs = [service(1, DateTime(2026, 11, 11)),
      service(2, DateTime(2026, 11, 11), version: 2),
      service(3, DateTime(2026, 11, 11), currency: 'USD'),
      service(4, DateTime(2026, 11, 11), kind: 'pickup', price: 125),
      {...service(5, DateTime(2026, 11, 11)), 'unitPriceMinorSnapshot': null},
      service(6, DateTime(2026, 11, 11), version: 0)];
    final before = jsonEncode(data.jobs);
    final result = AccountsSnapshot.read(data, AccountsRange(AccountsPeriod.day, DateTime(2026, 11, 11)), employee: false);
    expect(result.incomeByCurrency, {'EUR': 525, 'USD': 200});
    expect(result.lines, hasLength(4));
    expect(result.unpriced, 2);
    expect(jsonEncode(data.jobs), before);
  });

  test('real accounts reject fixtures while simulation includes them explicitly', () {
    for (final simulation in [false, true]) {
      final data = store(simulation: simulation); addTearDown(data.dispose);
      data.jobs = [service(1, DateTime(2026, 11, 11), fixture: true)];
      final result = AccountsSnapshot.read(data, AccountsRange(AccountsPeriod.day, DateTime(2026, 11, 11)), employee: false);
      expect(result.income, simulation ? 200 : 0);
    }
  });

  test('employee spending excludes owner-only expenses even outside simulation and deduplicates expense IDs', () {
    final data = store(); addTearDown(data.dispose);
    const category = 'Combustible';
    data.expenses = [WorkExpense(id: 'E1', minor: 125, category: category, date: DateTime(2026, 11, 11)),
      WorkExpense(id: 'E1', minor: 125, category: category, date: DateTime(2026, 11, 11)),
      WorkExpense(id: 'E2', minor: 900, category: 'Privado', date: DateTime(2026, 11, 11), ownerOnly: true)];
    final range = AccountsRange(AccountsPeriod.day, DateTime(2026, 11, 11));
    final employee = AccountsSnapshot.read(data, range, employee: true);
    expect(employee.spending, 125);
    expect(employee.categories, {category: 125});
    expect(AccountsSnapshot.read(data, range, employee: false).spending, 1025);
  });

  test('undated completed services are disclosed and excluded from period amounts', () {
    final data = store(); addTearDown(data.dispose);
    data.jobs = [{...service(1, DateTime(2026, 11, 11)), 'completedAt': 'invalid'}];
    final result = AccountsSnapshot.read(data, AccountsRange(AccountsPeriod.day, DateTime(2026, 11, 11)), employee: false);
    expect(result.undated, 1); expect(result.income, 0); expect(result.completed, 0);
  });
}
