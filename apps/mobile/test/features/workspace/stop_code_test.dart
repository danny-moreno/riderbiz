// RB-RUTA-040 P1: fixed stop ID. Synthetic addresses only.
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/stop_code.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

Map<String, dynamic> job(String id, String stop, {String zone = 'A1'}) => {
  'id': id, 'stop': stop, 'zone': zone, 'kind': 'delivery', 'status': 'pending',
};

void main() {
  test('one ID per stop and zone, in reading order', () {
    final jobs = [
      job('1', 'S:1'), job('2', 'S:2'), job('3', 'S:3', zone: 'B2'), job('4', 'S:4'),
    ];
    final counters = stampStopCodes(jobs, routeId: 'R');
    expect(jobs.map((j) => j[stopCodeKey]), ['A1-01', 'A1-02', 'B2-01', 'A1-03']);
    expect(counters, {'route': 'R', 'zones': {'A1-': 3, 'B2-': 1}});
  });

  test('two packages for the same recipient share the ID; rereading creates no third', () {
    final jobs = [job('8212', 'S:1'), job('9957', 'S:1')];
    stampStopCodes(jobs, routeId: 'R');
    expect(jobs.map((j) => stopCodeLabel(j, jobs)), ['A1-01·1', 'A1-01·2']);
    // A reread of 8212 keeps the same job: the stamp is idempotent (1, 2, 2).
    stampStopCodes(jobs, routeId: 'R');
    expect(jobs.length, 2);
    expect(jobs.map((j) => j[stopPieceKey]), [1, 2]);
  });

  test('the ID survives 100 reorders, street corrections and undo', () {
    final jobs = [for (var i = 0; i < 20; i++) job('$i', 'S:$i')];
    var counters = stampStopCodes(jobs, routeId: 'R');
    final before = {for (final j in jobs) j['id']: j[stopCodeKey]};
    for (var round = 0; round < 100; round++) {
      jobs.shuffle();
      final corrected = jobs[round % jobs.length];
      corrected['stopBeforeCorrection'] = corrected['stop'];
      corrected['stop'] = '${corrected['stop']}:fixed';
      counters = stampStopCodes(jobs, routeId: 'R', counters: counters);
      corrected['stop'] = corrected.remove('stopBeforeCorrection');
      counters = stampStopCodes(jobs, routeId: 'R', counters: counters);
    }
    expect({for (final j in jobs) j['id']: j[stopCodeKey]}, before);
  });

  test('a package read after a correction joins the corrected stop', () {
    final jobs = [job('1', 'S:new')..['stopBeforeCorrection'] = 'S:old'];
    stampStopCodes(jobs, routeId: 'R');
    jobs.add(job('2', 'S:old'));
    stampStopCodes(jobs, routeId: 'R');
    expect(jobs.map((j) => j[stopCodeKey]), ['A1-01', 'A1-01']);
    expect(jobs.last[stopPieceKey], 2);
  });

  test('a deleted package never frees its number in the same workday', () {
    final jobs = [job('1', 'S:1'), job('2', 'S:2')];
    var counters = stampStopCodes(jobs, routeId: 'R');
    jobs.removeLast();
    jobs.add(job('3', 'S:3'));
    counters = stampStopCodes(jobs, routeId: 'R', counters: counters);
    expect(jobs.last[stopCodeKey], 'A1-03');
    // A new workday starts again from 01.
    final tomorrow = [job('4', 'S:4')];
    stampStopCodes(tomorrow, routeId: 'R2', counters: counters);
    expect(tomorrow.single[stopCodeKey], 'A1-01');
  });

  test('without zone the ID is the number only, and holds no personal data', () {
    final jobs = [
      {...job('1', 'ADDRESS:ES:31001:p:mayor'), 'zone': null, 'address': 'Calle Mayor 1'},
    ];
    stampStopCodes(jobs, routeId: 'R');
    expect(jobs.single[stopCodeKey], '01');
    expect(RegExp(r'^[^:]*\d{2}$').hasMatch(jobs.single[stopCodeKey] as String), isTrue);
  });

  test('the store stamps saved jobs once and keeps them across saves', () async {
    final store = WorkspaceStore(memoryOnly: true);
    await store.replaceWorkload([job('1', 'S:1'), job('2', 'S:2')], 'R');
    expect(store.jobs.map((j) => j[stopCodeKey]), ['A1-01', 'A1-02']);
    await store.saveJobs([...store.jobs.reversed, job('3', 'S:1')]);
    final byId = {for (final j in store.jobs) j['id']: j};
    expect(byId['1']![stopCodeKey], 'A1-01');
    expect(byId['2']![stopCodeKey], 'A1-02');
    expect(byId['3']![stopCodeKey], 'A1-01');
    expect(byId['3']![stopPieceKey], 2);
  });
}
