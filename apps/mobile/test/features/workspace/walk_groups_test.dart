// RB-RUTA-042 (approved by Danny, 03/12/2026): portals delivered on foot
// from one stop. Danny's cases: 2-4, 3-6, 4-5, 2-4-1, 3-5-7.
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/walk_groups.dart';

String _stop(int portal, {String street = 'ULZAMA'}) => 'ADDRESS:ES:31610:villava:$street|$portal';

/// Portals along a 6 m wide street: odd side at x=0, even side at x=6 m;
/// each number moves ~6 m along the street (0.000054° of latitude).
Map<String, dynamic> _job(int portal, {String type = 'Calle', String street = 'Ulzama',
    bool exact = true, double? lat}) => {
  'stop': _stop(portal, street: street.toUpperCase()),
  'address': '$type $street $portal',
  if (exact) 'lat': lat ?? 42.81 + portal * 0.000027,
  if (exact) 'lon': portal.isOdd ? -1.6 : -1.6 + 0.000073,
};

List<WalkGroup> _groups(List<Map<String, dynamic>> jobs) => walkGroups(
    [for (final j in jobs) j['stop'] as String],
    {for (final j in jobs) j['stop'] as String: [j]});

List<List<String>> _portals(List<Map<String, dynamic>> jobs) =>
    [for (final g in _groups(jobs)) g.portals];

void main() {
  test('same side by numbering: 2-4 and 3-5-7, even without positions', () {
    expect(_portals([_job(2, exact: false), _job(4, exact: false)]), [['2', '4']]);
    expect(_portals([_job(3), _job(5), _job(7)]), [['3', '5', '7']]);
    expect(_groups([_job(2, exact: false), _job(4, exact: false)]).single.byNumbering, isTrue);
  });

  test('opposite sides only by the map: 4-5, 3-6, 2-4-1', () {
    expect(_portals([_job(4), _job(5)]), [['4', '5']]);
    expect(_portals([_job(3), _job(6)]), [['3', '6']]);
    expect(_portals([_job(2), _job(4), _job(1)]), [['1', '2', '4']]);
  });

  test('portal 2 facing 9 groups when the map says so; 3 and 6 do not when far', () {
    expect(_portals([_job(2), _job(9, lat: 42.81 + 2 * 0.000027)]), [['2', '9']]);
    expect(_portals([_job(3), _job(6, lat: 42.81 + 0.0009)]), isEmpty); // ~100 m
  });

  test('without exact positions, never across the street', () {
    expect(_portals([_job(4, exact: false), _job(5, exact: false)]), isEmpty);
    expect(_portals([_job(4), _job(5, exact: false)]), isEmpty);
  });

  test('wide streets: never across, same side yes', () {
    expect(_portals([_job(4, type: 'Avenida'), _job(5, type: 'Avenida')]), isEmpty);
    expect(_portals([_job(4, type: 'Avenida'), _job(6, type: 'Avenida')]), [['4', '6']]);
    // Industrial estates: later, with their own rule.
    expect(_portals([_job(4, type: 'Polígono'), _job(6, type: 'Polígono')]), isEmpty);
  });

  test('far numbers, other streets, more than 3, «s/n» and taken-out stops are not grouped', () {
    expect(_portals([_job(1), _job(11)]), isEmpty);
    expect(_portals([_job(3), _job(5, street: 'Mayor')]), isEmpty);
    expect(_groups([_job(1), _job(3), _job(5), _job(7)]).single.portals.length, 3);
    expect(_portals([_job(3), _job(5), _job(9)]), [['3', '5']]); // 3-5-9: 9 too far
    final s3 = _job(3), s5 = _job(5);
    expect(walkGroups([s3['stop'], s5['stop']], {s3['stop']: [s3], s5['stop']: [s5]},
        off: {s5['stop']}), isEmpty);
    expect(_portals([{'stop': 'ADDRESS:ES:31610:villava:ULZAMA|SN', 'address': 'Calle Ulzama s/n'}, _job(2)]), isEmpty);
  });

  test('same side with exact positions over 60 m is not grouped', () {
    expect(_portals([_job(3), _job(5, lat: 42.81 + 0.0009)]), isEmpty);
  });

  test('where to park and the route order', () {
    final jobs = [_job(1), _job(3), _job(5)];
    final g = _groups(jobs).single;
    expect(g.anchor, '3');
    expect(g.line, 'Aparca cerca del 3 · A pie: 1 · 3 · 5');
    // Members come together at the place of the first; nothing else moves.
    final order = [_stop(1), _stop(40, street: 'MAYOR'), _stop(3), _stop(5)];
    expect(walkOrder(order, [g]), [_stop(1), _stop(3), _stop(5), _stop(40, street: 'MAYOR')]);
  });

  group('nearestFirst (Danny, 05-12-2026): from where the van stopped', () {
    List<String> portals(List<Map<String, dynamic>> jobs) =>
        [for (final j in jobs) '${j['address']}'.split(' ').last];
    final route = [_job(5, exact: false), _job(2, exact: false), _job(3, exact: false)];

    test('without positions, from the portal to park at', () {
      expect(portals(nearestFirst(route, anchor: '2')), ['2', '3', '5']);
      expect(portals(nearestFirst(route, anchor: '5')), ['5', '3', '2']);
      expect(portals(nearestFirst(route)), ['5', '2', '3']);
    });

    test('with positions, from the portal nearest to the van', () {
      final jobs = [_job(5), _job(2), _job(3)];
      ({double lat, double lon}) at(Map<String, dynamic> j) =>
          (lat: (j['lat'] as num).toDouble(), lon: (j['lon'] as num).toDouble());
      expect(portals(nearestFirst(jobs, van: at(jobs[1]), anchor: '3')), ['2', '3', '5']);
      expect(portals(nearestFirst(jobs, van: at(jobs[0]), anchor: '3')), ['5', '3', '2']);
      // Far from every portal: the suggested one.
      expect(portals(nearestFirst(jobs, van: (lat: 42.9, lon: -1.6), anchor: '5')), ['5', '3', '2']);
    });

    test('packages of the same portal stay together and in order', () {
      final a = {..._job(3, exact: false), 'id': 'a'};
      final b = {..._job(3, exact: false), 'id': 'b'};
      final out = nearestFirst([a, _job(5, exact: false), b], anchor: '3');
      expect([for (final j in out) j['id'] ?? '${j['address']}'.split(' ').last], ['a', 'b', '5']);
    });
  });
}
