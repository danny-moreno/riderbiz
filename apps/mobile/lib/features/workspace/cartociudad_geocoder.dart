import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../postal/address_pattern.dart';
import 'harica_root.dart';
import '../postal/postal_resolver.dart';

/// Second address source (ADR-011): CartoCiudad, the IGN's official
/// geocoder of Spanish portals. Only street name, portal number and postcode
/// are sent; never the recipient's name, floor or door. Results use the same
/// row shape as the device geocoder.
typedef CartoCiudadFetch = Future<String?> Function(Uri uri);

Future<String?> _httpFetch(Uri uri) async {
  final context = SecurityContext(withTrustedRoots: true);
  try {
    context.setTrustedCertificatesBytes(utf8.encode(haricaTlsRsaRoot2021));
  } catch (_) {
    // Already trusted by the platform.
  }
  final client = HttpClient(context: context)..connectionTimeout = const Duration(seconds: 3);
  try {
    final request = await client.getUrl(uri).timeout(const Duration(seconds: 3));
    final response = await request.close().timeout(const Duration(seconds: 3));
    if (response.statusCode != 200) return null;
    return await response.transform(utf8.decoder).join().timeout(const Duration(seconds: 3));
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

/// Replaced in tests; production calls the public HTTPS service.
CartoCiudadFetch cartoCiudadFetch = _httpFetch;

/// The minimal query: street and portal, filtered by postcode.
Uri cartoCiudadQuery(String address, String cp) {
  final p = addressPattern(address);
  return Uri.https('www.cartociudad.es', '/geocoder/api/geocoder/candidates', {
    'q': [p.name, p.portal].where((s) => s.isNotEmpty).join(' '),
    'cod_postal_filter': cp.trim(),
    'limit': '5',
  });
}

/// Rows {road, house, cp, locality, country, lat, lon}. A bilingual street
/// («CALLE / KALEA MAYOR / NAGUSIA») yields one row per language.
List<Map<String, Object>> cartoCiudadRows(String body) {
  final rows = <Map<String, Object>>[];
  Object? decoded;
  try {
    decoded = jsonDecode(body);
  } catch (_) {
    return rows;
  }
  if (decoded is! List) return rows;
  for (final item in decoded.whereType<Map>()) {
    final lat = item['lat'], lng = item['lng'];
    if (lat is! num || lng is! num) continue;
    final place = '${item['poblacion'] ?? item['muni'] ?? ''}'.trim();
    var address = '${item['address'] ?? ''}'.trim();
    final comma = address.lastIndexOf(',');
    if (comma > 0) address = address.substring(0, comma).trim();
    final portal = item['portalNumber'];
    final house = portal is num && portal > 0 && item['noNumber'] != true ? '${portal.toInt()}' : '';
    if (house.isNotEmpty) address = address.replaceFirst(RegExp('\\s+$house[A-Z]?\$', caseSensitive: false), '');
    final tip = '${item['tip_via'] ?? ''}'.trim();
    final name = tip.isNotEmpty && address.toUpperCase().startsWith(tip.toUpperCase())
        ? address.substring(tip.length).trim() : address;
    final tips = tip.split('/').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final names = name.split(' / ').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    for (var i = 0; i < names.length; i++) {
      final type = tips.isEmpty ? '' : tips[i < tips.length ? i : 0];
      rows.add({'road': [type, names[i]].where((s) => s.isNotEmpty).join(' '), 'house': house,
        'cp': '${item['postalCode'] ?? ''}'.trim(), 'locality': place, 'country': 'ES',
        'province': '${item['province'] ?? ''}'.trim(),
        'lat': lat.toDouble(), 'lon': lng.toDouble()});
    }
  }
  return rows;
}

Future<List<Map<String, Object>>> cartoCiudadLookup(String address, String cp) async {
  if (addressPattern(address).portal.isEmpty || cp.trim().length != 5) return const [];
  final body = await cartoCiudadFetch(cartoCiudadQuery(address, cp));
  return body == null ? const [] : cartoCiudadRows(body);
}

/// Postcode of a label printed without one (GLS, warehouse labels), from the
/// official portals: street and portal, filtered by the printed locality or
/// province. Only a single postcode is returned; anything else is null.
Future<({String cp, String locality})?> deducePostcode(String street,
    {String locality = '', String province = ''}) async {
  final p = addressPattern(street);
  if (p.portal.isEmpty || (locality.isEmpty && province.isEmpty)) return null;
  String title(String s) => s.toLowerCase().split(' ')
      .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
  final body = await cartoCiudadFetch(Uri.https('www.cartociudad.es', '/geocoder/api/geocoder/candidates', {
    'q': '${p.name} ${p.portal}',
    'limit': '50',
    if (province.isNotEmpty) 'provincia_filter': title(province),
  }));
  if (body == null) return null;
  String plain(String s) => normalizePostalName(s).toUpperCase().trim();
  final wantedPlace = locality.split('/').map(plain).where((s) => s.isNotEmpty).toSet();
  final wantedProvince = plain(province);
  final found = <String, String>{};
  for (final row in cartoCiudadRows(body)) {
    if ('${row['house']}' != p.portal.replaceAll(RegExp(r'[^0-9]'), '')) continue;
    final rowPlaces = '${row['locality']}'.split('/').map(plain).toSet();
    final placeOk = wantedPlace.isEmpty || rowPlaces.any(wantedPlace.contains);
    final provinceOk = wantedProvince.isEmpty ||
        plain('${row['province']}').split(RegExp(r'[\s/]+')).contains(wantedProvince) ||
        plain('${row['province']}') == wantedProvince;
    if (!placeOk || !provinceOk) continue;
    final road = plain('${row['road']}'), name = plain(p.name);
    if (!(road == name || road.endsWith(' $name') || name.endsWith(' ${road.split(' ').skip(1).join(' ')}'))) continue;
    found['${row['cp']}'] = '${row['locality']}';
  }
  if (found.length != 1 || !RegExp(r'^\d{5}$').hasMatch(found.keys.single)) return null;
  return (cp: found.keys.single, locality: found.values.single);
}
