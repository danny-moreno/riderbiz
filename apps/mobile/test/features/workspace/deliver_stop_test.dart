// RB-RUTA-040 P3: deliver every package of one portal at once. Synthetic data.
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/parcel_workflow.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

Map<String, dynamic> job(String id, String stop, {String kind = 'delivery', String status = 'pending',
    String brand = 'GLS'}) => {
  'id': id, 'stop': stop, 'kind': kind, 'status': status, 'visibleBrand': brand,
  'zone': 'A', 'address': 'Calle Ulzama 23, 1D', 'fixture': true,
};

void main() {
  test('only two or more pending deliveries of the same portal and floor make a group', () {
    final groups = deliverableStopGroups([
      job('1', 'S:23'), job('2', 'S:23', brand: 'Amazon'), job('3', 'S:25'),
      job('4', 'S:23', kind: 'pickup'), job('5', 'S:23', status: 'absent'),
    ]);
    expect(groups.map((g) => g.map((j) => j['id'])), [['1', '2']]);
  });

  test('one button per floor; a floor in doubt is never bulk delivered', () {
    Map<String, dynamic> at(String id, String address) => {...job(id, 'S:23'), 'address': address};
    final groups = deliverableStopGroups([
      at('1', 'Calle Ulzama 23, 1D'), at('2', 'Calle Ulzama 23 1ºD'), at('3', 'Calle Ulzama 23, 3A'),
      at('4', 'Calle Ulzama 23, 3A'), at('5', 'Calle Ulzama 23, 2B'),
      at('6', 'Calle Ulzama 23, 10'), at('7', 'Calle Ulzama 23, 10'),
    ]);
    expect(groups.map((g) => g.map((j) => j['id'])), [['1', '2'], ['3', '4']]);
  });

  test('the button names how many and the floor, or the portal without floor', () {
    expect(deliverStopLabel([job('1', 'S:23'), job('2', 'S:23')]), 'Entregar los 2 al 1D');
    final house = [
      {...job('1', 'S:23'), 'address': 'Calle Ulzama 23'},
      {...job('2', 'S:23'), 'address': 'Calle Ulzama 23'},
    ];
    expect(deliverStopLabel(house), 'Entregar los 2 · Portal 23');
  });

  test('all packages are saved in one write, each with its own event and operator', () async {
    final store = WorkspaceStore(memoryOnly: true);
    await store.replaceWorkload([
      job('1', 'S:23'), job('2', 'S:23', brand: 'Amazon'), job('3', 'S:23', brand: 'CTT Express'),
      job('4', 'S:23'),
    ], 'R');
    await store.recordWorkResults([
      for (final id in ['1', '2', '3', '4'])
        (id: id, outcome: 'delivered', billing: <String, dynamic>{'carrierName': 'op-$id'}),
    ]);
    for (final j in store.jobs) {
      expect(j['status'], 'delivered');
      expect(j['resolved'], isTrue);
      expect(j['carrierName'], 'op-${j['id']}');
      expect((j['attempts'] as List).length, 1);
    }
  });

  test('if one package cannot be saved, none is', () async {
    final store = WorkspaceStore(memoryOnly: true);
    await store.replaceWorkload([job('1', 'S:23'), job('2', 'S:23', status: 'delivered')], 'R');
    await expectLater(store.recordWorkResults([
      (id: '1', outcome: 'delivered', billing: <String, dynamic>{}),
      (id: '2', outcome: 'delivered', billing: <String, dynamic>{}),
    ]), throwsStateError);
    expect(store.jobs.first['status'], 'pending');
  });

  test('a repeated confirmation never duplicates a result', () async {
    final store = WorkspaceStore(memoryOnly: true);
    await store.replaceWorkload([job('1', 'S:23'), job('2', 'S:23')], 'R');
    final results = [
      (id: '1' as Object, outcome: 'delivered', billing: <String, dynamic>{}),
      (id: '2' as Object, outcome: 'delivered', billing: <String, dynamic>{}),
    ];
    await store.recordWorkResults(results);
    await expectLater(store.recordWorkResults(results), throwsStateError);
    expect(store.jobs.map((j) => (j['attempts'] as List).length), [1, 1]);
  });
}
