import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

import '../../data/local/capture_assignment_database.dart';
import '../postal/postal_navarra_catalog.dart';
import '../postal/postal_resolver.dart';
import 'capture_assignment_store.dart';

/// Mismo mapa en «Personalizar zonas» (Danny, 05/12/2026): a load zone of
/// the van can hold whole municipalities or postcode areas of one (a
/// Pamplona postcode with its neighbourhoods, Mutilva's 31192…). The
/// localities of each area are what the reader uses to say where a parcel
/// goes.

/// Capture keys of the localities of a work area. A postcode area carries
/// its own localities (chosen on the map); a municipality takes the places
/// of its postcodes whose municipality or locality has its name.
Set<String> captureKeysForArea(PostalCatalog catalog, Map<dynamic, dynamic> area) {
  final known = {for (final p in catalog.places) capturePlaceKey(p): p};
  final own = area['placeKeys'];
  if (own is List) {
    return {
      for (final k in own)
        if (known['$k'] != null && !known['$k']!.requiresAddressReview) '$k',
    };
  }
  if (area['kind'] != 'municipality') return const {};
  final name = '${area['name'] ?? ''}';
  final names = {normalizePostalName(name), ...name.split('/').map(normalizePostalName)};
  final cps = [for (final cp in (area['cps'] as List? ?? const [])) '$cp'];
  return {
    for (final place in catalog.places)
      if (!place.requiresAddressReview &&
          cps.contains(place.postalCode) &&
          names.intersection({
            normalizePostalName(place.municipality),
            normalizePostalName(place.locality),
            ...place.aliases.map(normalizePostalName),
          }).isNotEmpty)
        capturePlaceKey(place),
  };
}

/// A load zone of the van after «Personalizar zonas»: [keys] are the
/// localities of its areas now; [dropped], those of the areas taken out.
typedef LoadZoneChange = ({String label, Set<String> keys, Set<String> dropped});

/// Moves the localities to the reader's load zones: each changed zone gets
/// its localities (taken from any other zone that had them, so none is in
/// two) and loses those of the areas taken out. Nothing happens before the
/// first reading, which builds the load zones from the van itself.
/// Returns how many load zones changed. Diagnostics carry counts only.
Future<int> syncLoadZones(List<LoadZoneChange> changes, {CaptureAssignmentDatabase? database}) async {
  if (changes.isEmpty) return 0;
  if (database == null && Platform.environment['FLUTTER_TEST'] == 'true') return 0;
  final db = database ?? CaptureAssignmentDatabase();
  try {
    final store = CaptureAssignmentStore(database: db, catalog: riderbizNavarraPostalCatalog);
    if ((await store.zones()).isEmpty) return 0;
    var changed = 0;
    for (final change in changes) {
      final zones = await store.zones();
      final label = change.label.trim().toUpperCase();
      // First free the localities from the other zones, then save this one.
      for (final other in zones.where((z) => z.zone.name != label)) {
        final keep = other.placeKeys.difference(change.keys);
        if (keep.length == other.placeKeys.length) continue;
        await store.saveZone(id: other.zone.id, name: other.zone.name, placeKeys: keep);
        changed++;
      }
      final target = zones.where((z) => z.zone.name == label).firstOrNull;
      final next = {...?target?.placeKeys.difference(change.dropped), ...change.keys};
      if (target == null && next.isEmpty) continue;
      if (target != null && setEquals(next, target.placeKeys)) continue;
      await store.saveZone(id: target?.zone.id, name: label, placeKeys: next);
      changed++;
    }
    debugPrint('REAL_FLOW stage=load_zone_sync zones=$changed');
    return changed;
  } finally {
    if (database == null) await db.close();
  }
}
