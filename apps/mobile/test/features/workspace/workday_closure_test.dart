import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/features/workspace/workday_summary.dart';
import 'package:riderbiz_mobile/features/workspace/workday_screen.dart';

final today = DateTime(2026, 11, 4, 18);
final tomorrow = DateTime(2026, 11, 5);
Map<String, dynamic> job(int id, {bool pickup = false}) => {
  'id': id,
  'kind': pickup ? 'pickup' : 'delivery',
  'status': 'pending',
  'stop': 'STOP-$id',
  'address': 'Calle ficticia $id',
  'recipient': 'Nombre ficticio',
  'lat': 42.8,
  'lon': -1.6,
  'observations': 'Puerta de prueba',
  'zone': 'A1',
};
Map<String, dynamic> billing(int price, {int version = 1}) => {
  'carrierId': 'C1',
  'carrierName': 'Operador de prueba',
  'tariffId': 'T$version',
  'tariffVersionSnapshot': version,
  'unitPriceMinorSnapshot': price,
  'currencySnapshot': 'EUR',
};
WorkspaceStore workspace({bool simulation = false, bool employee = false}) =>
    WorkspaceStore(memoryOnly: true, isSimulation: simulation)
      ..setup = {
        'workRouteId': 'DAY-1',
        'role': employee ? 'employee' : 'owner',
      }
      ..shiftStarted = true;

void main() {
  test('an unsuccessful delivery retries explicitly and retains its attempt without counting income', () async {
    final s = workspace()..jobs = [job(1)];
    addTearDown(s.dispose);
    await s.recordWorkResult(1, 'absent', at: today);
    await s.decideWorkRetry(1, retryToday: true);
    expect(unresolvedJob(s.jobs.single), isTrue);
    await s.retryWorkJob(1, at: today);
    expect(s.jobs.single['status'], 'pending');
    expect(s.jobs.single['attempts'], hasLength(2));
    await expectLater(s.retryWorkJob(1), throwsStateError);
    await s.recordWorkResult(1, 'delivered', billing: billing(125), at: today);
    await expectLater(
      s.recordWorkResult(1, 'delivered', billing: billing(125)),
      throwsStateError,
    );
    final c = await s.closeWorkday(at: today);
    expect(c['delivered'], 1);
    expect(c['incomeByCurrency'], {'EUR': 125});
  });
  test('delivery and pickup scheduled for another day permit closing without income', () async {
    final s = workspace()..jobs = [job(1), job(2, pickup: true)];
    addTearDown(s.dispose);
    await expectLater(
      s.rescheduleWorkJob(1, today, at: today),
      throwsArgumentError,
    );
    await s.rescheduleWorkJob(1, tomorrow, at: today);
    await s.recordWorkResult(2, 'not_collected', at: today);
    await s.rescheduleWorkJob(2, tomorrow, at: today);
    expect(s.jobs.where(unresolvedJob), isEmpty);
    final c = await s.closeWorkday(at: today);
    expect(c['rescheduledDeliveries'], 1);
    expect(c['rescheduledPickups'], 1);
    expect(c['delivered'], 0);
    expect(c['collected'], 0);
    expect(c['incomeByCurrency'], isEmpty);
    expect(s.shiftStarted, isFalse);
    expect(WorkdaySummary.csv(c, employee: false), contains('2026-11-05'));
    expect(s.jobs.first['address'], 'Calle ficticia 1');
  });
  test('closing refuses both unreviewed pending jobs and unanswered absence decisions', () async {
    final s = workspace()..jobs = [job(1)];
    addTearDown(s.dispose);
    await expectLater(s.closeWorkday(at: today), throwsStateError);
    await s.recordWorkResult(1, 'absent', at: today);
    await expectLater(s.closeWorkday(at: today), throwsStateError);
    await s.decideWorkRetry(1, retryToday: true);
    await expectLater(s.closeWorkday(at: today), throwsStateError);
    expect(s.workdayClosures, isEmpty);
    expect(s.shiftStarted, isTrue);
  });
  test(
    'no retry closes the result and purges real recipient data immediately',
    () async {
      final s = workspace()..jobs = [job(1)];
      addTearDown(s.dispose);
      await s.recordWorkResult(1, 'absent', at: today);
      await s.decideWorkRetry(1, retryToday: false);
      expect(unresolvedJob(s.jobs.single), isFalse);
      for (final key in [
        'recipient',
        'address',
        'stop',
        'lat',
        'lon',
        'observations',
      ]) {
        expect(s.jobs.single.containsKey(key), isFalse, reason: key);
      }
      await expectLater(s.retryWorkJob(1), throwsStateError);
      final c = await s.closeWorkday(at: today);
      expect(c['failedDeliveries'], 1);
      expect(c['incomeByCurrency'], isEmpty);
      expect(jsonEncode(c), isNot(contains('Calle ficticia')));
    },
  );
  test('closure is idempotent, keeps tariff versions and ignores subsequent price edits', () async {
    final s = workspace()..jobs = [job(1), job(2, pickup: true)];
    addTearDown(s.dispose);
    await s.recordWorkResult(1, 'delivered', billing: billing(125), at: today);
    await s.recordWorkResult(
      2,
      'collected',
      billing: billing(95, version: 2),
      at: today,
    );
    expect(s.jobs.first.containsKey('recipient'), isFalse);
    final c = await s.closeWorkday(at: today);
    s.jobs.first['unitPriceMinorSnapshot'] = 999;
    final again = await s.closeWorkday(at: today.add(const Duration(hours: 1)));
    expect(again, c);
    expect(s.workdayClosures, hasLength(1));
    expect(c['incomeByCurrency'], {'EUR': 220});
    expect(c['lines'], hasLength(2));
    await expectLater(s.saveJobs([]), throwsStateError);
    await expectLater(
      s.rescheduleWorkJob(1, tomorrow, at: today),
      throwsStateError,
    );
  });
  test(
    'persistence errors restore the open state and allow a safe retry',
    () async {
      var fail = false;
      String? raw;
      final s =
          WorkspaceStore(
              isSimulation: true,
              readData: () async => raw,
              writeData: (value) async {
                if (fail) throw StateError('disk');
                raw = value;
              },
            )
            ..setup = {'workRouteId': 'LOAD'}
            ..jobs = [job(1)]
            ..shiftStarted = true;
      addTearDown(s.dispose);
      await s.rescheduleWorkJob(1, tomorrow, at: today);
      fail = true;
      await expectLater(s.closeWorkday(at: today), throwsStateError);
      expect(s.workdayClosed, isFalse);
      expect(s.shiftStarted, isTrue);
      fail = false;
      await s.closeWorkday(at: today);
      final reopened = WorkspaceStore(
        isSimulation: true,
        readData: () async => raw,
        writeData: (_) async {},
      );
      addTearDown(reopened.dispose);
      await reopened.load();
      expect(reopened.workdayClosed, isTrue);
      expect(reopened.currentWorkdayClosure!['rescheduledDeliveries'], 1);
    },
  );
  test('a future service is carried into its date once, with unique identity and previous attempt', () async {
    final s = workspace()..jobs = [job(1), job(2, pickup: true)];
    addTearDown(s.dispose);
    for (final id in [1, 2]) {
      await s.rescheduleWorkJob(id, tomorrow, at: today);
    }
    await s.closeWorkday(at: today);
    await s.beginNextWorkday(at: today);
    expect(s.jobs, isEmpty);
    await s.beginNextWorkday(at: tomorrow);
    expect(s.jobs, hasLength(2));
    expect(s.jobs.map((j) => j['id']).toSet(), hasLength(2));
    expect(s.jobs.every((j) => j['status'] == 'pending'), isTrue);
    expect(s.jobs.first['attempts'], hasLength(2));
    for (final entry in s.jobs.toList()) {
      await s.recordWorkResult(
        entry['id'] as Object,
        entry['kind'] == 'pickup' ? 'collected' : 'delivered',
        billing: billing(100),
        at: tomorrow,
      );
    }
    await s.closeWorkday(at: tomorrow);
    await s.beginNextWorkday(at: tomorrow.add(const Duration(days: 1)));
    expect(s.jobs, isEmpty);
  });
  test('expenses are assigned once and employee reports exclude owner-only charges and revenue', () async {
    final s = workspace(employee: true)
      ..jobs = [job(1)]
      ..expenses = [
        WorkExpense(
          id: 'fuel',
          minor: 1000,
          category: 'Combustible',
          date: today,
        ),
        WorkExpense(
          id: 'sub',
          minor: 1999,
          category: 'Suscripción',
          date: today,
          ownerOnly: true,
        ),
      ];
    addTearDown(s.dispose);
    await s.recordWorkResult(1, 'delivered', billing: billing(125), at: today);
    final c = await s.closeWorkday(at: today);
    expect(c['expensesMinor'], 1000);
    final csv = WorkdaySummary.csv(c, employee: true);
    expect(csv, contains('Combustible'));
    expect(csv, isNot(contains('Suscripción')));
    expect(csv, isNot(contains('Operador de prueba')));
    await s.beginNextWorkday(at: today);
    await s.replaceWorkload([job(2)], 'DAY-2');
    await s.recordWorkResult(2, 'delivered', billing: billing(125), at: today);
    expect((await s.closeWorkday(at: today))['expensesMinor'], 0);
  });
}
