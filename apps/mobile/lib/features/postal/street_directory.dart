import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'address_pattern.dart';
import 'postal_resolver.dart' show normalizePostalName;
import 'street_rule_e.dart';

/// Offline street directory of the rider's province (Danny, 01/12/2026):
/// streets and portal numbers of each postcode, from CartoCiudad (IGN/CNIG,
/// CC BY 4.0). With it the reader confirms an address by street and portal
/// and takes the postcode from the rider's own zones; the portal is always
/// read from the label, never deduced.
class StreetDirectory {
  StreetDirectory(Map<String, Map<String, List<List<int>>>> byCp, this.source)
      : _byCp = {
          // Indexed by the street name without its type, as read names are
          // compared, once at load (not on every camera frame).
          for (final cp in byCp.entries)
            cp.key: () {
              final index = <String, List<List<int>>>{};
              for (final e in cp.value.entries) {
                final name = splitStreetType(e.key.replaceFirst('|', ' ')).name;
                (index[name] ??= []).addAll(e.value);
              }
              return index;
            }(),
        };
  final Map<String, Map<String, List<List<int>>>> _byCp; // cp -> name -> ranges

  /// Street names (without type) of [cp] that have [portal], for rule E.
  List<String> streetsWithPortal(String cp, int portal) => [
        for (final e in (_byCp[cp] ?? const <String, List<List<int>>>{}).entries)
          if (e.value.any((r) => portal >= r[0] && portal <= r[1] && portal % 2 == r[0] % 2)) e.key,
      ];

  /// Rule E (ADR-012) on the offline street list: the read street line of
  /// [cp] whose name is at most two letters from exactly one street with the
  /// read portal, with a margin of two over any other. Returns that name.
  String? ruleEStreet(String streetLine, String cp) {
    final p = addressPattern(streetLine);
    final portal = int.tryParse(RegExp(r'^\d+').stringMatch(p.portal) ?? '');
    if (portal == null) return null;
    final streets = streetsWithPortal(cp, portal);
    if (streets.isEmpty) return null;
    return ruleEChoose(normalizePostalName(p.name), streets).street;
  }
  final String source;

  static StreetDirectory parse(String json) {
    final doc = jsonDecode(json) as Map<String, dynamic>;
    final cps = <String, Map<String, List<List<int>>>>{};
    (doc['cps'] as Map<String, dynamic>).forEach((cp, streets) {
      cps[cp] = {
        for (final e in (streets as Map<String, dynamic>).entries)
          e.key: [for (final r in (e.value as List)) [(r as List)[0] as int, r[1] as int]],
      };
    });
    return StreetDirectory(cps, doc['source'] as String? ?? '');
  }

  static Future<StreetDirectory> load(String province) async =>
      parse(await rootBundle.loadString('assets/geo/callejero_$province.json'));

  /// Postcodes among [cps] where the read street line has that portal. The
  /// street name must match exactly once normalized (type, accents and
  /// spacing aside); a misread name finds nothing here and goes on as today.
  List<String> postcodesFor(String streetLine, Iterable<String> cps) {
    final p = addressPattern(streetLine);
    final portal = int.tryParse(RegExp(r'^\d+').stringMatch(p.portal) ?? '');
    final name = splitStreetType(normalizePostalName(p.name)).name;
    if (portal == null || name.isEmpty) return const [];
    final out = <String>[];
    for (final cp in cps) {
      final streets = _byCp[cp];
      if (streets == null) continue;
      final ranges = streets[name];
      if (ranges != null && ranges.any((r) => portal >= r[0] && portal <= r[1] && portal % 2 == r[0] % 2)) {
        out.add(cp);
      }
    }
    return out;
  }
}
