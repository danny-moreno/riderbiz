import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/maps_overlay.dart';
import 'package:riderbiz_mobile/features/workspace/stop_code.dart';

// Fictitious packages: no real address or recipient.
Map<String, dynamic> _portal(int n, {List<String> tags = const [], String note = '',
    String kind = 'delivery', String status = 'pending'}) => {
  'id': '$n-${tags.length}-$kind', 'kind': kind, 'status': status,
  'stop': 'ADDRESS:ES:31610:villava:ULZAMA|$n', 'address': 'Calle Ulzama $n',
  stopCodeKey: 'A-0$n', 'observationTags': tags,
  'observationsEnabled': note.isNotEmpty, 'observations': note,
};

void main() {
  test('RB-NAV-002: a group on foot says portals and where to park, never the street', () {
    final jobs = [
      _portal(1, tags: ['bulky']), _portal(1), _portal(3, note: 'Dejar en la portería'),
      _portal(3), _portal(5), _portal(5, status: 'delivered'),
    ];
    final c = MapsOverlayContent.of('ADDRESS:ES:31610:villava:ULZAMA|1', jobs)!;
    expect(c.grouped, isTrue);
    expect(c.code, 'A-01');
    expect(c.packages, 5);
    expect(c.countLine, '5 paquetes en portal 1, 3, 5');
    expect(c.park, startsWith('Aparca cerca del '));
    expect(c.stripLine, '5 entregas agrupadas · ${c.park}');
    expect(c.chips.map((e) => e.label), ['1 voluminoso', '1 observación']);
    final shown = c.payload(dark: true).toString();
    expect(shown, isNot(contains('Ulzama')));
    expect(shown, isNot(contains('portería')));
    expect(shown, isNot(contains('ADDRESS')));
    expect(c.payload(dark: false)['stripTitle'], 'Próxima parada · A-01');
  });

  test('RB-NAV-002: one stop counts deliveries and pickups; plural tags', () {
    final jobs = [
      _portal(7, tags: ['fragile']), _portal(7, tags: ['fragile', 'bag']),
      _portal(7, kind: 'pickup'),
    ];
    final c = MapsOverlayContent.of('ADDRESS:ES:31610:villava:ULZAMA|7', jobs)!;
    expect(c.grouped, isFalse);
    expect(c.park, isNull);
    expect(c.countLine, '2 entregas · 1 recogida');
    expect(c.stripLine, '2 entregas · 1 recogida');
    expect(c.chips.map((e) => e.label), ['2 frágiles', '1 bolsa']);
    expect(c.payload(dark: false)['describeBubble'], 'Parada A-07, 3 paquetes. Toca para abrir RiderBiz.');
  });

  test('RB-NAV-002: nothing pending, nothing over Maps; results parse', () {
    expect(MapsOverlayContent.of('x', [_portal(2, status: 'delivered')]), isNull);
    expect(MapsOverlayResult.parse('shown'), MapsOverlayResult.shown);
    expect(MapsOverlayResult.parse('locked').notShown, isTrue);
    expect(MapsOverlayResult.parse('permission_required'), MapsOverlayResult.permissionRequired);
    expect(MapsOverlayResult.parse(null), MapsOverlayResult.unavailable);
    expect(MapsOverlayContent.stoppedSpeed, closeTo(0.56, .01));
  });
}
