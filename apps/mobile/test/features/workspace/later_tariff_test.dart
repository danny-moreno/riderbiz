import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/workday_summary.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

void main() {
  test('a closed day prices only its services with no amount, and marks them', () {
    final closure = WorkdaySummary.build(id: 'D1', worker: 'R', at: DateTime.utc(2026, 11, 22, 18),
      simulation: false, role: 'owner', expenses: const [], jobs: [
        {'id': 1, 'kind': 'delivery', 'status': 'delivered', 'carrierId': 'op1', 'visibleBrand': 'GLS (Logisfashion)'},
        <String, dynamic>{'id': 2, 'kind': 'delivery', 'status': 'delivered', 'carrierId': 'op1', 'tariffId': 't0',
          'tariffVersionSnapshot': 1, 'unitPriceMinorSnapshot': 100, 'currencySnapshot': 'EUR'},
        {'id': 3, 'kind': 'delivery', 'status': 'delivered', 'carrierId': 'op2'},
      ]);
    expect(closure['unpriced'], 2);
    final next = WorkdaySummary.withLaterTariffs(closure,
        {'op1': (id: 't1', version: 2, delivery: 150, pickup: null, currency: 'EUR', vatIncluded: false)}, DateTime.utc(2026, 11, 23));
    expect(next, isNotNull);
    expect(next!['unpriced'], 1); // op2 still has no tariff
    expect(next['incomeByCurrency'], {'EUR': 250});
    final jobs = (next['jobs'] as List).cast<Map>();
    expect(jobs.firstWhere((j) => j['id'] == 2)['unitPriceMinorSnapshot'], 100); // never touched
    expect(jobs.firstWhere((j) => j['id'] == 1)['tariffAppliedAfterClose'], isNotNull);
    expect(next['tariffsAppliedAfterClose'], 1);
    expect(next['closedAt'], closure['closedAt']);
    expect(WorkdaySummary.viaCounts(next['jobs'] as List), {'GLS (Logisfashion)': 1});
    expect(WorkdaySummary.withLaterTariffs(next, {}, DateTime.utc(2026, 11, 24)), isNull);
  });

  test('«Cuentas»: services in the current load and the history take a later tariff too', () async {
    final store = WorkspaceStore(memoryOnly: true);
    addTearDown(store.dispose);
    store.jobs = [<String, dynamic>{'id': 1, 'kind': 'delivery', 'status': 'delivered', 'carrierId': 'op1'},
      {'id': 2, 'kind': 'delivery', 'status': 'delivered', 'carrierId': 'op1', 'tariffId': 't0',
        'tariffVersionSnapshot': 1, 'unitPriceMinorSnapshot': 90, 'currencySnapshot': 'EUR'}];
    store.workloadHistory = [<String, dynamic>{'id': 'L0', 'jobs': [<String, dynamic>{'id': 3, 'kind': 'delivery', 'status': 'delivered', 'carrierId': 'op1'}]}];
    final priced = await store.applyLaterTariffs({'op1': (id: 't1', version: 2, delivery: 150, pickup: null, currency: 'EUR', vatIncluded: false)});
    expect(priced, 2);
    expect(store.jobs.first['unitPriceMinorSnapshot'], 150);
    expect(store.jobs.last['unitPriceMinorSnapshot'], 90); // never touched
    expect((store.workloadHistory.single['jobs'] as List).single['unitPriceMinorSnapshot'], 150);
  });
}
