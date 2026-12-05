import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/capture_assignment/capture_assignment_store.dart';
import 'package:riderbiz_mobile/features/operator_settings/zone_map_picker.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';

// Map of «Zona de reparto» (Danny, 27/11/2026): every municipality and every
// Pamplona neighbourhood carries postcodes known to the postal catalogue,
// and the sources are cited.
void main() {
  final data = ZoneMapData.parse(File('assets/geo/navarra_zones.json').readAsStringSync(),
      placesSource: File('assets/geo/navarra_places.json').readAsStringSync());
  test('municipalities and Pamplona neighbourhoods with their postcodes', () {
    expect(data.municipalities.length, 272);
    expect(data.barrios.length, 14);
    expect(data.barrios.every((b) => b.cps.isNotEmpty), isTrue);
    final burlada = data.municipalities.firstWhere((m) => m.name.startsWith('Burlada'));
    expect(burlada.cps, ['31600']);
    expect(data.attribution.join(' '), contains('Gobierno de Navarra'));
    expect(data.attribution.join(' '), contains('Ayuntamiento de Pamplona'));
  });
  test('a point inside Burlada belongs to Burlada', () {
    final burlada = data.municipalities.firstWhere((m) => m.name.startsWith('Burlada'));
    expect(burlada.contains(const Offset(-1.614, 42.826)), isTrue);
    expect(burlada.contains(const Offset(-1.70, 42.70)), isFalse);
  });
  test('the postcodes of the map exist in the postal catalogue', () {
    final missing = {
      for (final a in [...data.municipalities, ...data.barrios])
        for (final cp in a.cps)
          if (riderbizNavarraPostalCatalog.lookup('ES', cp).isEmpty) cp,
    };
    expect(missing.length, lessThan(5), reason: 'sin catálogo: $missing');
  });

  // 30/11/2026: tapping a municipality marks only its own localities, even
  // when it shares the postcode with its neighbours.
  final resolved = data.resolve(riderbizNavarraPostalCatalog, capturePlaceKey);
  String muni(String key) =>
      riderbizNavarraPostalCatalog.places.firstWhere((p) => capturePlaceKey(p) == key).municipality;
  test('a municipality marks only its own localities of a shared postcode', () {
    final sarries = resolved.municipalities.firstWhere((m) => m.name.startsWith('Sarriés'));
    expect(sarries.cps, ['31451']);
    expect(sarries.placeKeys, isNotEmpty);
    expect(sarries.placeKeys.map(muni).toSet(), {'Sarriés / Sartze'});
    final urroz = resolved.municipalities.firstWhere((m) => m.name.startsWith('Urroz Villa'));
    expect(urroz.placeKeys.map(muni).toSet(), {'Urroz-Villa'});
    expect(resolved.municipalities.where((m) => m.placeKeys.isEmpty), isEmpty);
    // Every municipality finds its own localities (accents and articles
    // aside), so none marks its neighbours by mistake.
    final others = [
      for (final m in resolved.municipalities)
        if (m.placeKeys.map(muni).toSet().length != 1) m.name,
    ];
    expect(others, isEmpty);
  });
  test('a Pamplona neighbourhood never marks another municipality', () {
    for (final b in resolved.barrios) {
      expect(b.placeKeys, isNotEmpty, reason: b.name);
      expect(b.placeKeys.map(muni).toSet(), {'Pamplona / Iruña'}, reason: b.name);
    }
  });
  test('every name is written inside its area', () {
    for (final a in [...resolved.municipalities, ...resolved.barrios]) {
      expect(a.contains(a.labelPoint), isTrue, reason: a.name);
    }
  });
  // 03/12/2026 (Danny): only postcodes were seen, some of them away from
  // their area. Names never leave their area, towns are written at their
  // real point and the Pamplona neighbourhoods appear when zooming in.
  group('names on the map', () {
    var bounds = resolved.municipalities.first.bounds;
    for (final m in resolved.municipalities) {
      bounds = bounds.expandToInclude(m.bounds);
    }
    const view = Rect.fromLTWH(0, 0, 380, 540);
    const k0 = .73; // cos(latitude) of Navarra
    Size measure(String text, ZoneLabelKind kind) {
      final lines = text.split('\n');
      final w = lines.map((l) => l.length).reduce((x, y) => x > y ? x : y) * 6.2;
      return kind == ZoneLabelKind.postcode ? Size(w + 10, 15) : Size(w, lines.length * 12.5);
    }
    Offset Function(Offset) screenOf(double k, Offset focus) =>
        (g) => Offset((g.dx - focus.dx) * k * k0 + 190, (focus.dy - g.dy) * k + 270);
    List<ZoneLabel> at(double k, Offset focus, {bool detail = true, Map<Object, ZoneLabelMemory> before = const {}}) =>
        ZoneLabelLayout.place(
          previous: before,
          data: resolved,
          toScreen: screenOf(k, focus),
          toGeo: (p) => Offset((p.dx - 190) / (k * k0) + focus.dx, focus.dy - (p.dy - 270) / k),
          sizes: measure,
          viewport: view,
          names: k * bounds.height / 540 >= ZoneLabelLayout.detailZoom,
          showDetail: detail && k * bounds.height / 540 >= ZoneLabelLayout.detailZoom,
        );
    final whole = 540 / bounds.height;
    final pamplona = resolved.municipalities.firstWhere((m) => m.name.startsWith('Pamplona'));
    final fill = [540 / pamplona.bounds.height, 380 / (pamplona.bounds.width * k0)].reduce((x, y) => x < y ? x : y);
    final views = <String, List<ZoneLabel>>{
      'Navarra': at(whole, bounds.center),
      for (final z in [3, 5, 8, 12, 16, 25]) 'Pamplona x$z': at(whole * z, pamplona.bounds.center),
      'Pamplona llena': at(fill, pamplona.bounds.center),
      'Tudela x5': at(whole * 5, const Offset(-1.606, 42.062)),
      'Estella x8': at(whole * 8, const Offset(-2.03, 42.67)),
    };

    test('every name stays inside its own area and none covers another', () {
      for (final MapEntry(key: name, value: labels) in views.entries) {
        expect(labels, isNotEmpty, reason: name);
        for (final l in labels) {
          expect(view.contains(l.rect.topLeft) && view.contains(l.rect.bottomRight), isTrue, reason: '$name ${l.text}');
        }
        for (var i = 0; i < labels.length; i++) {
          for (var j = i + 1; j < labels.length; j++) {
            expect(labels[i].rect.overlaps(labels[j].rect), isFalse,
                reason: '$name: ${labels[i].text} / ${labels[j].text}');
          }
        }
      }
      // Areas: every corner and middle of the name is inside the area.
      for (final (z, focus) in [(1.0, bounds.center), (3.0, pamplona.bounds.center), (8.0, pamplona.bounds.center), (25.0, pamplona.bounds.center)]) {
        final k = whole * z;
        Offset toGeo(Offset p) => Offset((p.dx - 190) / (k * k0) + focus.dx, focus.dy - (p.dy - 270) / k);
        for (final l in at(k, focus)) {
          if (l.area == null) continue;
          final r = l.rect;
          // A neighbourhood name keeps its centre lines inside; the others, the whole text.
          final points = l.kind == ZoneLabelKind.barrio
              ? [r.center, r.centerLeft, r.centerRight, r.topCenter, r.bottomCenter]
              : [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight, r.centerLeft, r.centerRight];
          for (final c in points) {
            expect(l.area!.contains(toGeo(c)), isTrue, reason: 'zoom $z: ${l.text} sale de ${l.area!.name}');
          }
        }
      }
    });

    test('a town is written beside its own point', () {
      final k = whole * 5;
      final toScreen = screenOf(k, pamplona.bounds.center);
      final towns = views['Pamplona x5']!.where((l) => l.place != null).toList();
      expect(towns.map((l) => l.text), containsAll(['Burlada', 'Barañáin', 'Villava']));
      for (final l in towns) {
        expect((l.dot! - toScreen(l.place!.point)).distance, lessThan(.01), reason: l.text);
        expect(l.rect.inflate(ZoneLabelLayout.dotRadius + 4).contains(l.dot!), isTrue, reason: l.text);
      }
      // Zoomed out, only the large towns and the municipalities are named.
      final overview = views['Navarra']!;
      expect(overview.map((l) => l.kind).toSet(), {ZoneLabelKind.majorPlace, ZoneLabelKind.municipality});
      expect(overview.map((l) => l.text), containsAll(['Pamplona', 'Tudela', 'Estella-Lizarra']));
    });

    test('the 14 Pamplona neighbourhoods are named when zooming in', () {
      // Zoomed in on each neighbourhood (the map goes up to x25), with the
      // postcode areas drawn, its name is on the screen.
      final missing = [
        for (final b in resolved.barrios)
          if (!at(whole * 25, b.labelPoint).any((l) => l.kind == ZoneLabelKind.barrio && identical(l.area, b))) b.name,
      ];
      expect(missing, isEmpty);
    });

    test('postcode tags appear zoomed in, never in the list-only map', () {
      final tags = views['Pamplona llena']!.where((l) => l.kind == ZoneLabelKind.postcode).map((l) => l.text).toSet();
      expect(tags.length, greaterThanOrEqualTo(6), reason: '$tags');
      final plain = at(fill, pamplona.bounds.center, detail: false);
      expect(plain.where((l) => l.kind == ZoneLabelKind.postcode), isEmpty);
      expect(plain.where((l) => l.kind == ZoneLabelKind.barrio), isNotEmpty);
    });

    test('names keep their place while panning', () {
      final k = whole * 8;
      final focus = pamplona.bounds.center;
      final toGeo = (Offset p) => Offset((p.dx - 190) / (k * k0) + focus.dx, focus.dy - (p.dy - 270) / k);
      final first = at(k, focus);
      final memory = <Object, ZoneLabelMemory>{
        for (final l in first) l.key: (point: toGeo(l.rect.center), text: l.text, slot: l.slot),
      };
      final panned = at(k, focus + Offset(10 / (k * k0), 0), before: memory);
      var same = 0, staying = 0;
      for (final l in first.where((l) => l.rect.left - 10 > 14)) {
        staying++;
        final after = panned.where((p) => p.key == l.key).firstOrNull;
        if (after != null && after.text == l.text &&
            (after.rect.center - (l.rect.center - const Offset(10, 0))).distance < .01) {
          same++;
        }
      }
      expect(staying, greaterThan(10));
      expect(same, greaterThanOrEqualTo(staying - 2));
    });
  });

  test('every locality of the postal catalogue has its point on the map', () {
    String norm(String s) {
      const plain = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'à': 'a', 'è': 'e', 'ò': 'o'};
      var n = s.split('/').first.toLowerCase().split('').map((c) => plain[c] ?? c).join();
      n = n.replaceAll(RegExp(r',\s*(el|la|los|las)\s*$'), '').replaceAll(RegExp(r'^(el|la|los|las)\s+'), '');
      return n.replaceAll(RegExp(r'[^a-zñ]+'), ' ').trim();
    }
    expect(resolved.places.length, greaterThan(900));
    final names = {for (final p in resolved.places) ...p.name.split('/').map(norm)};
    final missing = {
      for (final p in riderbizNavarraPostalCatalog.places)
        if (!names.contains(norm(p.locality))) p.locality,
    };
    expect(missing, isEmpty);
    expect(resolved.attribution.join(' '), contains('Nomenclátor de Navarra'));
  });

  // 30/11/2026 (Danny): zoomed in, the map is split by the official postcode
  // areas of each municipality (IDENA), so Noáin, Mutilva or Mendebaldea are
  // marked by their own postcode.
  test('every municipality is split into its official postcode areas', () {
    expect(resolved.postcodes.length, greaterThan(resolved.municipalities.length));
    for (final m in resolved.municipalities) {
      final parts = resolved.postcodes.where((p) => p.id == m.id).toList();
      expect(parts, isNotEmpty, reason: m.name);
      expect({for (final p in parts) ...p.placeKeys}.difference(m.placeKeys), isEmpty, reason: m.name);
    }
    for (final p in resolved.postcodes) {
      expect(p.contains(p.labelPoint), isTrue, reason: '${p.name} ${p.cps}');
    }
  });
  test('Noáin, Mutilva and Mendebaldea have their own postcode area', () {
    ZoneArea part(String municipality, String cp) =>
        resolved.postcodes.firstWhere((p) => p.name.startsWith(municipality) && p.cps.single == cp);
    final noain = part('Valle de Elorz', '31110');
    expect(noain.placeKeys.map(muni).toSet(), {'Valle de Elorz / Elortzibar'});
    expect(noain.label, contains('Noáin'));
    expect(part('Aranguren', '31192').label, contains('Mutilva'));
    expect(part('Pamplona', '31008').label, contains('Mendebaldea'));
    expect(part('Pamplona', '31005').label, contains('Milagrosa'));
    // Sarriguren (Egüés, 31621) does not mark Burlada.
    expect(part('Valle de Egüés', '31621').placeKeys.map(muni).toSet(), {'Valle de Egüés / Eguesibar'});
  });
}
