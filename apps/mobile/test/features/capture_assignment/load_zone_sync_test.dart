import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/capture_assignment_database.dart';
import 'package:riderbiz_mobile/features/capture_assignment/capture_assignment_store.dart';
import 'package:riderbiz_mobile/features/capture_assignment/load_zone_sync.dart';
import 'package:riderbiz_mobile/features/operator_settings/zone_map_picker.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';
import 'package:riderbiz_mobile/features/workspace/work_area_map_screen.dart';

// Danny, 05/12/2026: «Personalizar zonas» uses the same map as «Zona de
// reparto», so a load zone can take a postcode area (a Pamplona postcode
// with its neighbourhoods) and the reader assigns by its localities.
void main() {
  final catalog = riderbizNavarraPostalCatalog;
  final map = ZoneMapData.parse(File('assets/geo/navarra_zones.json').readAsStringSync(),
          placesSource: File('assets/geo/navarra_places.json').readAsStringSync())
      .resolve(catalog, capturePlaceKey);
  ZoneArea part(String municipality, String cp) =>
      map.postcodes.firstWhere((p) => p.name.startsWith(municipality) && p.cps.single == cp);
  String municipalityOf(String key) => catalog.places.firstWhere((p) => capturePlaceKey(p) == key).municipality;

  test('a postcode area takes only the localities of its municipality', () {
    final mendebaldea = workAreaForPostcode(part('Pamplona', '31008'));
    expect(mendebaldea['id'], 'postcode:31008:31201');
    expect(mendebaldea['name'], allOf(startsWith('31008 · '), contains('Mendebaldea'), endsWith('· Pamplona')));
    final keys = captureKeysForArea(catalog, mendebaldea);
    expect(keys, isNotEmpty);
    expect(keys.map(municipalityOf).toSet(), {'Pamplona / Iruña'});
    // Mutilva's postcode is not the whole of Aranguren.
    final mutilva = captureKeysForArea(catalog, workAreaForPostcode(part('Aranguren', '31192')));
    final aranguren = map.municipalities.firstWhere((m) => m.name.startsWith('Aranguren'));
    expect(mutilva, isNotEmpty);
    expect(mutilva.length, lessThanOrEqualTo(aranguren.placeKeys.length));
  });

  test('a municipality still takes its localities by name and postcode', () {
    final villava = captureKeysForArea(catalog, workAreaForMunicipality('31258', 'Villava/Atarrabia', ['31610']));
    expect(villava, isNotEmpty);
    expect(villava.map(municipalityOf).toSet(), {'Villava / Atarrabia'});
  });

  group('load zones of the reader', () {
    late CaptureAssignmentDatabase db;
    late CaptureAssignmentStore store;
    setUp(() {
      db = CaptureAssignmentDatabase.forTesting(NativeDatabase.memory());
      store = CaptureAssignmentStore(database: db, catalog: catalog);
    });
    tearDown(() => db.close());

    test('nothing changes before the first reading builds them', () async {
      final keys = captureKeysForArea(catalog, workAreaForPostcode(part('Pamplona', '31008')));
      expect(await syncLoadZones([(label: 'A1', keys: keys, dropped: {})], database: db), 0);
      expect(await store.zones(), isEmpty);
    });

    test('a zone takes its postcode areas from another zone and loses the ones taken out', () async {
      final mendebaldea = captureKeysForArea(catalog, workAreaForPostcode(part('Pamplona', '31008')));
      final ensanche = captureKeysForArea(catalog, workAreaForPostcode(part('Pamplona', '31002')));
      final villava = captureKeysForArea(catalog, workAreaForMunicipality('31258', 'Villava/Atarrabia', ['31610']));
      expect(mendebaldea.intersection(ensanche), isEmpty);
      await store.saveZone(name: 'A1', placeKeys: {...mendebaldea, ...villava});
      await store.saveZone(name: 'B1', placeKeys: ensanche);
      // A1 now has Ensanche instead of Mendebaldea; Villava stays.
      final changed = await syncLoadZones([(label: 'A1', keys: ensanche, dropped: mendebaldea)], database: db);
      expect(changed, 2);
      final zones = {for (final z in await store.zones()) z.zone.name: z.placeKeys};
      expect(zones['A1'], {...ensanche, ...villava});
      expect(zones['B1'], isEmpty);
      // No locality in two zones.
      expect(zones['A1']!.intersection(zones['B1']!), isEmpty);
    });

    test('a new zone of the van becomes a load zone of the reader', () async {
      final villava = captureKeysForArea(catalog, workAreaForMunicipality('31258', 'Villava/Atarrabia', ['31610']));
      final mutilva = captureKeysForArea(catalog, workAreaForPostcode(part('Aranguren', '31192')));
      await store.saveZone(name: 'A1', placeKeys: villava);
      await syncLoadZones([(label: 'c2', keys: mutilva, dropped: {})], database: db);
      final zones = {for (final z in await store.zones()) z.zone.name: z.placeKeys};
      expect(zones['C2'], mutilva);
      expect(zones['A1'], villava);
    });
  });
}
