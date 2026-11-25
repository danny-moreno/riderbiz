import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/features/workspace/workday_summary.dart';

Map<String, dynamic> parcel(int id, {bool pickup = false}) => {
  'id': id, 'kind': pickup ? 'pickup' : 'delivery', 'status': 'pending',
  'stop': 'STOP-$id', 'address': 'Dirección ficticia $id',
  'recipient': 'Destinatario ficticio', 'zone': 'A1',
};
Map<String, dynamic> price(int minor) => {
  'carrierId': 'OP', 'carrierName': 'Operador de prueba',
  'tariffId': 'T1', 'tariffVersionSnapshot': 1,
  'unitPriceMinorSnapshot': minor, 'currencySnapshot': 'EUR',
};
WorkspaceStore memory() => WorkspaceStore(memoryOnly: true)
  ..setup = {'workRouteId': 'FLOW-DAY', 'role': 'owner'}
  ..shiftStarted = true;

void main() {
  test('failed result and retry queue are committed together; a later success keeps attempts', () async {
    final store = memory()..jobs = [parcel(1)];
    addTearDown(store.dispose);
    await store.recordWorkResult(1, 'absent', retryLater: true);
    expect(store.jobs.single['retryToday'], isTrue);
    expect(store.jobs.single['resolved'], isFalse);
    await expectLater(store.closeWorkday(), throwsStateError);
    await store.recordWorkResult(1, 'delivered', allowRetryOutcome: true, billing: price(125));
    expect(store.jobs.single['attempts'], hasLength(2));
    expect(store.jobs.single['retryToday'], isFalse);
    expect(store.jobs.single.containsKey('address'), isFalse);
    final closed = await store.closeWorkday();
    expect(closed['delivered'], 1);
    expect(closed['failedDeliveries'], 0);
    expect(closed['incomeByCurrency'], {'EUR': 125});
  });

  test('return to operator is a failed delivery, not future scheduled work', () async {
    final store = memory()..jobs = [{...parcel(1), 'scheduledFor': '2026-12-20T00:00:00.000'}];
    addTearDown(store.dispose);
    await store.recordWorkResult(1, 'absent', retryLater: true);
    await store.returnWorkJobToOperator(1);
    expect(store.jobs.single['status'], 'absent');
    expect(store.jobs.single['resolved'], isTrue);
    expect(store.jobs.single['returnedToOperator'], isTrue);
    expect(store.jobs.single.containsKey('scheduledFor'), isFalse);
    expect(store.jobs.single.containsKey('recipient'), isFalse);
    final closed = await store.closeWorkday();
    expect(closed['failedDeliveries'], 1);
    expect(closed['returnedToOperator'], 1);
    expect(closed['rescheduledDeliveries'], 0);
    expect(closed['incomeByCurrency'], isEmpty);
    expect(WorkdaySummary.csv(closed, employee: false), contains('Entregas devueltas al operador'));
    await store.beginNextWorkday(at: DateTime.now().add(const Duration(days: 10)));
    expect(store.jobs, isEmpty);
  });

  test('failed persistence rolls back both queue entry and operator return', () async {
    var fail = true;
    String? saved;
    final store = WorkspaceStore(readData: () async => saved, writeData: (value) async {
      if (fail) throw StateError('write unavailable');
      saved = value;
    })..jobs = [parcel(1)];
    addTearDown(store.dispose);
    await expectLater(store.recordWorkResult(1, 'absent', retryLater: true), throwsStateError);
    expect(store.jobs.single['status'], 'pending');
    expect(store.jobs.single['attempts'], isNull);
    fail = false;
    await store.recordWorkResult(1, 'absent', retryLater: true);
    fail = true;
    await expectLater(store.returnWorkJobToOperator(1), throwsStateError);
    expect(store.jobs.single['resolved'], isFalse);
    expect(store.jobs.single['returnedToOperator'], isNull);
    expect(store.jobs.single['address'], isNotNull);
    fail = false;
    await store.returnWorkJobToOperator(1);
    final reopened = WorkspaceStore(readData: () async => saved);
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(reopened.jobs.single['returnedToOperator'], isTrue);
    expect(jsonDecode(saved!)['jobs'], hasLength(1));
  });

  test('double confirmation cannot duplicate a result or income', () async {
    final store = memory()..jobs = [parcel(1)];
    addTearDown(store.dispose);
    final first = store.recordWorkResult(1, 'delivered', billing: price(125));
    final duplicate = expectLater(
      store.recordWorkResult(1, 'delivered', billing: price(125)), throwsStateError);
    await first;
    await duplicate;
    final summary = await store.closeWorkday();
    expect(summary['incomeByCurrency'], {'EUR': 125});
    expect(store.jobs.single['attempts'], hasLength(1));
  });

  test('deliveries and pickups earn once; operator returns earn zero', () async {
    final store = memory()..jobs = [parcel(1), parcel(2, pickup: true), {...parcel(3), ...price(999)}];
    addTearDown(store.dispose);
    await store.recordWorkResult(1, 'delivered', billing: price(125));
    await store.recordWorkResult(2, 'not_collected', retryLater: true);
    await store.recordWorkResult(2, 'collected', allowRetryOutcome: true, billing: price(250));
    await store.returnWorkJobToOperator(3);
    final summary = await store.closeWorkday();
    expect(summary['total'], 3);
    expect(summary['delivered'], 1);
    expect(summary['collected'], 1);
    expect(summary['failedDeliveries'], 1);
    expect(summary['returnedToOperator'], 1);
    expect(summary['pending'], 0);
    expect(summary['incomeByCurrency'], {'EUR': 375});
  });

  test('late observation edits cannot overwrite a completed result', () async {
    final store = memory()..jobs = [parcel(1)];
    addTearDown(store.dispose);
    final completed = store.recordWorkResult(1, 'delivered', billing: price(125));
    final observation = expectLater(store.saveWorkObservation(1, text: 'Late edit'), throwsStateError);
    await completed;
    await observation;
    expect(store.jobs.single['status'], 'delivered');
    expect(store.jobs.single.containsKey('observations'), isFalse);
  });
}
