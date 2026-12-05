import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

import '../../data/local/postal_configuration_database.dart';
import 'postal_configuration_store.dart';
import 'postal_navarra_catalog.dart';
import 'postal_resolver.dart';
import 'postal_route_context.dart';

/// Cambio 1 (Danny, 04-12-2026): the localities of the load zones pass on
/// their own to the reader. Only a union: nothing is ever removed, and a
/// reader on «Todas las localidades» (no selection) is never narrowed.

/// Same comparison as the zone map: first part of a bilingual name, no
/// accents, article moved or dropped («Busto, El» = «El Busto»).
String _municipalityKey(String name) {
  const plain = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'à': 'a', 'è': 'e', 'ò': 'o'};
  var n = name.split('/').first.toLowerCase();
  n = n.split('').map((c) => plain[c] ?? c).join();
  n = n.replaceAll(RegExp(r',\s*(el|la|los|las)\s*$'), '').replaceAll(RegExp(r'^(el|la|los|las)\s+'), '');
  return n.replaceAll(RegExp(r'[^a-zñ]+'), ' ').trim();
}

/// Place ids of the postal catalogue (the keys of «Localidades del
/// recorrido») for the work areas: the places of the area's postcodes that
/// belong to its municipality; if none matches by name, every place of
/// those postcodes, as the zone map does.
Set<String> readerPlaceIdsForAreas(PostalCatalog catalog, Iterable<Map<String, dynamic>> areas) {
  final ids = <String>{};
  for (final area in areas) {
    final cps = [for (final cp in (area['cps'] as List? ?? const [])) '$cp'];
    final all = [for (final cp in cps) ...catalog.lookup('ES', cp)];
    if (all.isEmpty) continue;
    final name = '${area['municipality'] ?? area['name'] ?? ''}';
    final own = all.where((p) => _municipalityKey(p.municipality) == _municipalityKey(name)).toList();
    ids.addAll((own.isEmpty ? all : own).map((p) => p.id));
  }
  return ids;
}

/// The reader scope with [placeIds] added, or null when nothing changes:
/// «Todas las localidades» stays as it is, and so does a scope that already
/// has them.
PostalRouteContext? unionReaderScope(PostalRouteContext current, Set<String> placeIds) {
  if (current.placeIds.isEmpty) return null;
  final added = placeIds.difference(current.placeIds);
  if (added.isEmpty) return null;
  return PostalRouteContext(countryCode: current.countryCode, placeIds: {...current.placeIds, ...added});
}

Future<void> _queue = Future.value();

/// Adds the localities of [areas] to the saved reader scope and returns how
/// many were added (0 if none or on «Todas»). Calls run one after another.
/// The diagnostic carries counts only, never places or addresses.
Future<int> syncZoneAreasToReaderScope(
  List<Map<String, dynamic>> areas, {
  PostalConfigurationDatabase? database,
}) {
  final run = _queue.then((_) => _sync(areas, database));
  _queue = run.then((_) {}, onError: (_) {});
  return run;
}

Future<int> _sync(List<Map<String, dynamic>> areas, PostalConfigurationDatabase? injected) async {
  if (areas.isEmpty) return 0;
  // Widget tests have no device database (path_provider); they inject one.
  if (injected == null && Platform.environment['FLUTTER_TEST'] == 'true') return 0;
  final db = injected ?? PostalConfigurationDatabase();
  try {
    final store = PostalConfigurationStore(
      database: db,
      reference: riderbizNavarraPostalCatalog,
      metadata: navarraPostalMetadata,
    );
    final catalog = await store.prepare();
    final current = await store.loadOrCreate();
    final next = unionReaderScope(current, readerPlaceIdsForAreas(catalog, areas));
    final added = next == null ? 0 : next.placeIds.length - current.placeIds.length;
    if (next != null) await store.save(next);
    debugPrint('REAL_FLOW stage=zone_scope_sync added=$added'
        '${current.placeIds.isEmpty ? ' scope=all' : ''}');
    return added;
  } finally {
    if (injected == null) await db.close();
  }
}

/// The one confirmation line, or null when nothing was added.
String? readerScopeMessage(int added) => added <= 0
    ? null
    : added == 1
        ? '1 localidad añadida al lector'
        : '$added localidades añadidas al lector';
