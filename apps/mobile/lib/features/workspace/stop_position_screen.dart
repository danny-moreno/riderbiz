import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../postal/postal_navarra_catalog.dart';
import '../postal/address_pattern.dart';
import 'cartociudad_geocoder.dart';
import '../postal/street_rule_e.dart';
export '../postal/address_pattern.dart';
import '../postal/postal_resolver.dart';
import '../../theme/riderbiz_palette.dart';
import '../route_optimization/route_optimization_models.dart';

typedef ReviewedStop = ({String address, String cp, String locality});

/// The part the map can locate: street name and portal, without floor/door.
String _entrance(String address) {
  final p = addressPattern(address);
  return p.portal.isEmpty ? address.trim() : '${p.name} ${p.portal}';
}

/// Street names as maps and labels write them differently: «C/», «Cl.» or
/// «Calle», «Avda.» or «Avenida», with or without «de», «del», «la»… The
/// street type is kept (a Plaza is not a Calle); only spelling variants and
/// linking particles are removed. Numbers are untouched.
String canonicalStreet(String text) {
  final plain = normalizePostalName(text).toUpperCase()
      .replaceAll(RegExp(r'\bC\s*/\s*'), 'CALLE ').replaceAll(RegExp(r'[,./-]+'), ' ');
  const types = {'C': 'CALLE', 'CL': 'CALLE', 'CALLE': 'CALLE', 'AV': 'AVENIDA', 'AVD': 'AVENIDA',
    'AVDA': 'AVENIDA', 'AVENIDA': 'AVENIDA', 'PZA': 'PLAZA', 'PL': 'PLAZA', 'PLAZA': 'PLAZA',
    'PS': 'PASEO', 'PO': 'PASEO', 'PASEO': 'PASEO', 'CTRA': 'CARRETERA', 'CARRETERA': 'CARRETERA',
    'TRAV': 'TRAVESIA', 'TRAVESIA': 'TRAVESIA', 'CMNO': 'CAMINO', 'CAMINO': 'CAMINO', 'RDA': 'RONDA', 'RONDA': 'RONDA'};
  const particles = {'DE', 'DEL', 'LA', 'LAS', 'LOS', 'EL', 'D'};
  final tokens = plain.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  return [
    for (var i = 0; i < tokens.length; i++)
      if (!(i > 0 && particles.contains(tokens[i]))) i == 0 ? (types[tokens[i]] ?? tokens[i]) : tokens[i],
  ].join(' ');
}

const _streetTypes = {'CALLE', 'AVENIDA', 'PLAZA', 'PASEO', 'CARRETERA', 'TRAVESIA', 'CAMINO', 'RONDA'};

/// Same street when both canonical forms are equal, or when one of them was
/// written without its street type («Ulzama 23» and «Calle Ulzama 23»). Two
/// different types (Calle and Plaza) are never the same street.
bool sameStreet(String a, String b) {
  final x = canonicalStreet(a), y = canonicalStreet(b);
  if (x == y) return true;
  final xs = x.split(' '), ys = y.split(' ');
  final xt = xs.isNotEmpty && _streetTypes.contains(xs.first);
  final yt = ys.isNotEmpty && _streetTypes.contains(ys.first);
  if (xt == yt) return false;
  return (xt ? xs.skip(1).join(' ') : x) == (yt ? ys.skip(1).join(' ') : y);
}

/// A postcode or a locality centroid is insufficient to position a delivery.
/// The locality may be written as any name of the official list for that
/// postcode (for example the Basque and Spanish names of the same place).
RouteCoordinate? matchReviewedStop(String street, String cp, String locality, String country, List<dynamic> rows,
    {void Function(String)? diagnostic, void Function(bool approximate)? onApproximate}) {
  final listed = country.toUpperCase() == 'ES' ? postcodeLocalities(cp) : const <String>{};
  final localityNames = locality.split('/').map(_plain).where((s) => s.isNotEmpty).toSet();
  final readListed = localityNames.any(listed.contains);
  bool sameLocality(String rowLocality) {
    final names = rowLocality.split('/').map(_plain).toSet();
    return names.any(localityNames.contains) || (readListed && names.any(listed.contains));
  }
  final read = addressPattern(street);
  final points = <(double, double)>{};
  final streetLevel = <(double, double)>{};
  var withHouse = 0, cpOk = 0, localityOk = 0, roadOk = 0;
  for (final row in rows.whereType<Map>()) {
    String field(String key) => (row[key] as String? ?? '').trim();
    final road = field('road'), house = field('house'), rowCp = field('cp');
    final lat = row['lat'], lon = row['lon'];
    if (road.isEmpty || field('country').toUpperCase() != country.toUpperCase() ||
        lat is! num || lon is! num || !lat.isFinite || !lon.isFinite || lat.abs() > 90 || lon.abs() > 180) {
      continue;
    }
    final placeOk = sameLocality(field('locality'));
    // Some map results omit the postcode; the locality of that postcode then decides.
    final postcodeOk = rowCp == cp || (rowCp.isEmpty && placeOk);
    if (house.isNotEmpty) withHouse++;
    if (postcodeOk) cpOk++;
    if (placeOk) localityOk++;
    if (sameStreet(road, read.name)) roadOk++;
    if (!postcodeOk || !placeOk) continue;
    // Street name and portal must match; floor and door never take part.
    if (house.isNotEmpty && sameStreet('$road $house', _entrance(street))) {
      points.add((lat.toDouble(), lon.toDouble()));
    } else if (house.isEmpty && read.portal.isNotEmpty && sameStreet(road, read.name)) {
      // The map knows the street but not its portals: the street position is
      // used only when no portal position exists.
      streetLevel.add((lat.toDouble(), lon.toDouble()));
    }
  }
  diagnostic?.call('REAL_GEOCODE rows=${rows.length} with_house=$withHouse postcode_ok=$cpOk '
      'locality_ok=$localityOk road_ok=$roadOk portal_match=${points.length} street_level=${streetLevel.length}');
  final chosen = points.length == 1 ? points.single : points.isEmpty && streetLevel.length == 1 ? streetLevel.single : null;
  onApproximate?.call(chosen != null && points.length != 1);
  return chosen == null ? null : RouteCoordinate(latitude: chosen.$1, longitude: chosen.$2);
}

bool needsStopTextReview(Map<String, dynamic> job) {
  final address = (job['address'] as String? ?? '').trim();
  final cp = (job['cp'] as String? ?? '').trim();
  final locality = (job['locality'] as String? ?? '').trim();
  final country = job['country'] as String? ?? 'ES';
  return address.isEmpty || locality.isEmpty || cp.isEmpty ||
      (country == 'ES' && !RegExp(r'^(?:0[1-9]|[1-4]\d|5[0-2])\d{3}$').hasMatch(cp));
}

Future<List<dynamic>?> _lookupRows(String address, String cp, String locality, String country) async {
  try {
    return await const MethodChannel('riderbiz/stop-address').invokeListMethod<dynamic>('resolve', {
      'address': address, 'cp': cp, 'locality': locality, 'country': country,
    }).timeout(const Duration(seconds: 8));
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  } on TimeoutException {
    return null;
  }
}

Future<RouteCoordinate?> locateWrittenStop(ReviewedStop text, String country) async =>
    (await locateWrittenStopDetailed(text, country))?.point;

/// The map position and whether it is only the street's (the map does not
/// know that portal). An approximate position stays marked on the stop.
/// Order (ADR-011): device map with the exact portal; CartoCiudad with the
/// exact portal; the street position from either, marked approximate.
Future<({RouteCoordinate point, bool approximate, String source})?> locateWrittenStopDetailed(
    ReviewedStop text, String country) async {
  const diagnostics = bool.fromEnvironment('OCR_DIAGNOSTICS');
  ({RouteCoordinate point, bool approximate})? match(List<dynamic> rows, String source) {
    var approximate = false;
    final point = matchReviewedStop(text.address, text.cp, text.locality, country, rows,
        diagnostic: diagnostics ? (line) => debugPrint('$line source=$source') : null,
        onApproximate: (value) => approximate = value);
    return point == null ? null : (point: point, approximate: approximate);
  }
  final device = await _lookupRows(_entrance(text.address), text.cp, text.locality, country);
  final first = device == null ? null : match(device, 'device');
  if (first != null && !first.approximate) return (point: first.point, approximate: false, source: 'device');
  if (country.toUpperCase() == 'ES') {
    final official = match(await cartoCiudadLookup(text.address, text.cp), 'cartociudad');
    if (official != null && !official.approximate) {
      return (point: official.point, approximate: false, source: 'cartociudad');
    }
    if (first == null && official != null) return (point: official.point, approximate: true, source: 'cartociudad');
  }
  return first == null ? null : (point: first.point, approximate: true, source: 'device');
}

/// A nearby address the map knows inside the postcode read on the label,
/// offered only for the rider to confirm.
typedef StopCandidate = ({String address, String cp, String locality, RouteCoordinate point,
    bool sameLocality, bool inStreetList, int distance});

String _plain(String text) => normalizePostalName(text).toUpperCase()
    .replaceAll(RegExp(r'[,./-]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

int _distance(String a, String b) {
  var previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final row = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      final best = previous[j - 1] + cost, insert = row[j - 1] + 1, remove = previous[j] + 1;
      row[j] = best < insert ? (best < remove ? best : remove) : (insert < remove ? insert : remove);
    }
    previous = row;
  }
  return previous[b.length];
}

/// Splits "CALLE MAYOR 12, 1D" (or with spaces) into the street name, the
/// portal number and the floor/door. The portal is never changed by a suggestion.
({String name, String house, String unit}) splitStopStreet(String address) {
  final p = addressPattern(address);
  return (name: p.name, house: p.portal, unit: p.floor);
}

/// Localities of the official list for this postcode. Empty when the postcode
/// is outside the list; then only the read locality is known.
Set<String> postcodeLocalities(String cp, {PostalCatalog? catalog}) => {
  for (final place in (catalog ?? riderbizNavarraPostalCatalog).lookup('ES', cp.trim()))
    for (final name in [place.locality, ...place.aliases]) _plain(name),
}..remove('');

/// Street names of the official list for this postcode that are close to the
/// read name but not equal, each with the locality that owns it. Spelling
/// only: it never proposes a house number.
List<({String street, String locality})> nearbyCatalogStreets(String readName, String cp,
    {PostalCatalog? catalog, int limit = 3}) {
  final read = _plain(readName);
  if (read.isEmpty) return const [];
  final scored = <(int, String, String)>[];
  final seen = <String>{};
  for (final place in (catalog ?? riderbizNavarraPostalCatalog).lookup('ES', cp.trim())) {
    for (final name in place.streetNames) {
      final plain = _plain(name);
      if (plain == read || plain.isEmpty || !seen.add(plain)) continue;
      final d = _distance(plain, read);
      final longest = plain.length > read.length ? plain.length : read.length;
      if (d <= (longest / 4).ceil()) scored.add((d, name, place.locality));
    }
  }
  scored.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  return [for (final s in scored.take(limit)) (street: s.$2, locality: s.$3)];
}

/// The closest addresses among the map rows, always inside the postcode read
/// on the label: the postcode is the anchor and only the street is searched
/// within it. Only the same portal number is offered. When the official list
/// covers the postcode, the locality must be one of its localities.
List<StopCandidate> nearestStopCandidates(ReviewedStop text, String country, List<dynamic> rows,
    {Set<String> streetList = const {}, Set<String> localities = const {}, int limit = 3}) {
  final read = splitStopStreet(text.address);
  final cpRead = text.cp.trim();
  if (read.house.isEmpty || cpRead.isEmpty) return const [];
  final readName = canonicalStreet(read.name);
  final readLocalities = text.locality.split('/').map(_plain).where((s) => s.isNotEmpty).toSet();
  final listed = streetList.map(_plain).toSet();
  final scored = <(int, StopCandidate, String)>[];
  for (final row in rows.whereType<Map>()) {
    String field(String key) => (row[key] as String? ?? '').trim();
    final road = field('road'), house = field('house').replaceAll(' ', '');
    final cp = field('cp'), locality = field('locality');
    final lat = row['lat'], lon = row['lon'];
    final rowLocalities = locality.split('/').map(_plain).toSet();
    if (road.isEmpty || cp != cpRead || locality.isEmpty ||
        field('country').toUpperCase() != country.toUpperCase() ||
        _plain(house) != _plain(read.house) ||
        (localities.isNotEmpty && !rowLocalities.any(localities.contains)) ||
        lat is! num || lon is! num || !lat.isFinite || !lon.isFinite || lat.abs() > 90 || lon.abs() > 180) {
      continue;
    }
    final roadName = canonicalStreet(road);
    final d = _distance(roadName, readName);
    final longest = roadName.length > readName.length ? roadName.length : readName.length;
    if (d > (longest / 3).ceil()) continue;
    // One address once: the device map and CartoCiudad write the same street
    // differently («CALLE ULZAMA» / «Calle Ulzama», with or without its type,
    // «Villava» / «Villava/Atarrabia»). The best-scored spelling is kept.
    final words = roadName.split(' ');
    final bare = words.length > 1 && _streetTypes.contains(words.first) ? words.skip(1).join(' ') : roadName;
    // Different localities of one postcode are different places; the names
    // of one locality («Villava» / «Villava/Atarrabia») are the same place.
    final key = '$bare|${_plain(house)}|${_plain(locality.split('/').first)}';
    final sameLocality = rowLocalities.any(readLocalities.contains);
    final inList = listed.contains(_plain(road)) || listed.map(canonicalStreet).contains(roadName);
    final address = ['${_titleStreet(road)} $house', if (read.unit.isNotEmpty) read.unit].join(', ');
    final score = d * 2 + (inList ? 0 : 1) + (sameLocality ? 0 : 2);
    final previous = scored.indexWhere((e) => e.$3 == key);
    if (previous >= 0) {
      if (scored[previous].$1 <= score) continue;
      scored.removeAt(previous);
    }
    scored.add((score, (
      address: address, cp: cp, locality: locality,
      point: RouteCoordinate(latitude: lat.toDouble(), longitude: lon.toDouble()),
      sameLocality: sameLocality, inStreetList: inList, distance: d), key));
  }
  scored.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final s in scored.take(limit)) s.$2];
}

/// «CALLE ULZAMA» → «Calle Ulzama»; linking particles stay lower case.
String _titleStreet(String road) => road.toLowerCase().split(' ').map((w) => w.isEmpty ? w
    : const {'de', 'del', 'la', 'las', 'los', 'el', 'y'}.contains(w) ? w : w[0].toUpperCase() + w.substring(1)).join(' ');

/// Starts from the postcode read on the label: the official list of that
/// postcode gives the close street spellings and their localities, and the
/// map is asked only inside that postcode.
Future<List<StopCandidate>> findStopCandidates(ReviewedStop text, String country) async {
  final read = splitStopStreet(text.address);
  final cp = text.cp.trim();
  if (read.house.isEmpty || cp.isEmpty) return const [];
  final listedStreets = country == 'ES' ? nearbyCatalogStreets(read.name, cp) : const <({String street, String locality})>[];
  final rows = <dynamic>[];
  for (final listed in listedStreets) {
    rows.addAll(await _lookupRows('${listed.street} ${read.house}', cp, listed.locality, country) ?? const []);
  }
  rows.addAll(await _lookupRows(_entrance(text.address), cp, text.locality, country) ?? const []);
  // CartoCiudad (IGN) matches a misread street name inside the postcode
  // («Ulzma 23» → «Calle Ulzama 23»); the device map usually returns nothing.
  if (country == 'ES') {
    try {
      rows.addAll(await cartoCiudadLookup(text.address, cp));
    } catch (_) {}
  }
  final all = country == 'ES'
      ? {for (final place in riderbizNavarraPostalCatalog.lookup('ES', cp)) ...place.streetNames}
      : <String>{};
  return nearestStopCandidates(text, country, rows, streetList: all,
      localities: country == 'ES' ? postcodeLocalities(cp) : const {});
}

/// RiderBiz corrects by itself only when nothing is in doubt: a single
/// candidate, in the read postcode and locality, with the read portal number,
/// at most two letters away from the read street and, where the official
/// street list covers the postcode, present in that list. Anything else goes
/// to the notice. The correction stays marked and can be undone.
StopCandidate? automaticStopCorrection(List<StopCandidate> candidates, {required bool streetListCovers,
    String? read, String? cp, void Function(String)? diagnostic}) {
  if (read == null) {
    if (candidates.length != 1) return null;
    final c = candidates.single;
    if (!c.sameLocality || c.distance > 2 || (streetListCovers && !c.inStreetList)) return null;
    return c;
  }
  // Rule E (ADR-012): candidates are the official addresses with the read
  // portal in the read postcode; the official street list of the postcode
  // (where available) also counts for the margin, which only makes it stricter.
  final local = candidates.where((c) => c.sameLocality).toList();
  final streets = <String>{
    for (final c in local) addressPattern(c.address).name,
    if (cp != null)
      for (final place in riderbizNavarraPostalCatalog.lookup('ES', cp.trim())) ...place.streetNames,
  };
  final choice = ruleEChoose(addressPattern(read).name, streets);
  diagnostic?.call('REAL_RULE_E outcome=${choice.outcome.name} distance=${choice.distance} '
      'margin=${choice.margin} candidates=${local.length}');
  if (choice.street == null) return null;
  final picked = local.where((c) => ruleEDistance(addressPattern(c.address).name, choice.street!) == 0).toList();
  // The chosen street must be one the map found with the read portal.
  return picked.length == 1 ? picked.single : null;
}

/// True when the official street list has streets for this postcode.
bool streetListCovers(String cp, String country) => country == 'ES' &&
    riderbizNavarraPostalCatalog.lookup('ES', cp.trim()).any((p) => p.streetNames.isNotEmpty);

/// Map proposals for a label printed without its street: addresses with a
/// portal inside the read postcode, returned for the rider to confirm.
Future<List<String>> streetProposalsFromMap(String printed, String cp, String locality,
    {Duration timeout = const Duration(seconds: 3)}) async {
  final unit = printedUnit(printed, locality);
  List<dynamic>? rows;
  try {
    rows = await _lookupRows(printed, cp, locality, 'ES').timeout(timeout);
  } catch (_) {
    rows = null;
  }
  final out = <String>{};
  for (final row in (rows ?? const []).whereType<Map>()) {
    final road = (row['road'] as String? ?? '').trim(), house = (row['house'] as String? ?? '').trim();
    if (road.isEmpty || house.isEmpty || (row['cp'] as String? ?? '').trim() != cp.trim()) continue;
    out.add([road, house, if (unit.isNotEmpty) unit].join(' '));
    if (out.length == 3) break;
  }
  return out.toList();
}

/// Result of the not-found notice: a confirmed candidate, a manual edit, or nothing.
typedef StopNotFoundChoice = ({StopCandidate? candidate, bool manual});

/// Brand rules (Flutter colour rules v1.0): one dominant Volt action per view,
/// pending state in amber with its icon, neutral outlines for the rest, and
/// colours only from the theme tokens.
class StopNotFoundDialog extends StatelessWidget {
  const StopNotFoundDialog({required this.read, required this.candidates, super.key});
  final ReviewedStop read;
  final List<StopCandidate> candidates;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = RiderBizColors.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    String detail(StopCandidate c) => [
      '${c.cp} ${c.locality}',
      c.sameLocality ? 'portal exacto' : 'otra localidad del mismo CP',
      if (c.inStreetList) 'en el callejero',
    ].join(' · ');
    const compact = Size(112, 48);
    return Dialog(insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(padding: const EdgeInsets.all(18), child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(label: 'Aviso pendiente: dirección no encontrada', child: Row(children: [
              Icon(Icons.schedule_rounded, color: tokens.pending, size: 20),
              const SizedBox(width: 6),
              Flexible(child: Text('Dirección no encontrada',
                  style: theme.textTheme.labelLarge?.copyWith(color: tokens.pending, fontWeight: FontWeight.w700))),
            ])),
            const SizedBox(height: 8),
            Text('No se encuentra esta dirección', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Partimos del código postal leído. La calle no coincide con ningún portal de ese código postal; '
                'puede haber una palabra mal leída.', style: muted),
            const SizedBox(height: 12),
            DecoratedBox(
              decoration: BoxDecoration(color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14)),
              child: Padding(padding: const EdgeInsets.all(12), child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Leído en la etiqueta', style: muted),
                  Text(read.address, style: theme.textTheme.titleMedium),
                  Text('${read.cp} · ${read.locality}', style: muted),
                ])),
            ),
            const SizedBox(height: 14),
            Text(candidates.isEmpty ? 'No hay coincidencias con este número de portal en ${read.cp}.'
                : 'Coincidencias más cercanas en ${read.cp}', style: theme.textTheme.titleSmall),
            for (final (i, c) in candidates.indexed)
              Padding(padding: const EdgeInsets.only(top: 8), child: DecoratedBox(
                decoration: BoxDecoration(color: scheme.surface,
                    border: Border.all(color: i == 0 ? tokens.outline : scheme.outlineVariant),
                    borderRadius: BorderRadius.circular(14)),
                child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 8, 8), child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.address, style: theme.textTheme.titleMedium),
                    Text(detail(c), style: muted),
                  ])),
                  const SizedBox(width: 8),
                  // The closest match is the single dominant action; the
                  // others keep a neutral outline.
                  i == 0
                      ? FilledButton(key: Key('stop-candidate-$i'),
                          style: FilledButton.styleFrom(minimumSize: compact),
                          onPressed: () => Navigator.pop<StopNotFoundChoice>(context, (candidate: c, manual: false)),
                          child: const Text('Confirmar'))
                      : OutlinedButton(key: Key('stop-candidate-$i'),
                          style: OutlinedButton.styleFrom(minimumSize: compact),
                          onPressed: () => Navigator.pop<StopNotFoundChoice>(context, (candidate: c, manual: false)),
                          child: const Text('Confirmar')),
                ])),
              )),
            const SizedBox(height: 14),
            OutlinedButton(key: const Key('stop-candidate-manual'),
                onPressed: () => Navigator.pop<StopNotFoundChoice>(context, (candidate: null, manual: true)),
                child: const Text('Corregir a mano')),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Ahora no')),
            Text('Nada se aplica sin tu confirmación.', textAlign: TextAlign.center, style: muted),
          ]))));
  }
}

class StopAddressDialog extends StatefulWidget {
  const StopAddressDialog({required this.address, required this.cp, required this.locality,
    required this.country, this.onConfirm, super.key});
  final String address, cp, locality, country;
  final Future<void> Function(ReviewedStop)? onConfirm;
  @override
  State<StopAddressDialog> createState() => _StopAddressDialogState();
}

class _StopAddressDialogState extends State<StopAddressDialog> {
  final _form = GlobalKey<FormState>();
  late String _street = widget.address.trim();
  late String _cp = widget.cp.trim();
  late String _locality = widget.locality.trim();
  bool _saving = false;
  String? _error;

  Future<void> _confirm() async {
    if (_saving || !_form.currentState!.validate()) return;
    final text = (address: _street, cp: _cp, locality: _locality);
    setState(() { _saving = true; _error = null; });
    try {
      await widget.onConfirm?.call(text);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) Navigator.pop<ReviewedStop>(context, text);
    } catch (_) {
      if (mounted) setState(() { _saving = false; _error = 'No se pudo guardar. Vuelve a intentarlo.'; });
    }
  }

  Widget _field(String label, String initial, ValueChanged<String> changed, {bool postal = false}) {
    return Padding(padding: const EdgeInsets.only(top: 14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        Semantics(label: label, child: TextFormField(
          initialValue: initial, enabled: !_saving, maxLines: postal ? 1 : null,
          keyboardType: postal && widget.country == 'ES' ? TextInputType.number : TextInputType.streetAddress,
          decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12)),
          onChanged: (value) => changed(value.trim()),
          validator: (value) {
            final v = value?.trim() ?? '';
            if (v.isEmpty) return 'Completa este campo.';
            if (postal && widget.country == 'ES' && !RegExp(r'^(?:0[1-9]|[1-4]\d|5[0-2])\d{3}$').hasMatch(v)) {
              return 'Comprueba el código postal.';
            }
            return null;
          },
        )),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(padding: const EdgeInsets.all(18), child: Form(key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Verificar dirección', style: Theme.of(context).textTheme.titleLarge),
            _field('Calle y número', widget.address, (v) => _street = v),
            _field('Código postal', widget.cp, (v) => _cp = v, postal: true),
            _field('Localidad', widget.locality, (v) => _locality = v),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _saving ? null : _confirm,
                child: Text(_saving ? 'Guardando…' : 'Confirmar dirección', textAlign: TextAlign.center)),
            TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
          ])))));
  }
}

/// The corrected text with the letters that changed highlighted: the common
/// start and end of both strings stay plain.
TextSpan correctionDiff(String read, String corrected, TextStyle? style, Color highlight) {
  var start = 0;
  while (start < read.length && start < corrected.length && read[start] == corrected[start]) {
    start++;
  }
  var end = 0;
  while (end < read.length - start && end < corrected.length - start &&
      read[read.length - 1 - end] == corrected[corrected.length - 1 - end]) {
    end++;
  }
  final middle = corrected.substring(start, corrected.length - end);
  return TextSpan(style: style, children: [
    TextSpan(text: corrected.substring(0, start)),
    if (middle.isNotEmpty) TextSpan(text: middle, style: TextStyle(backgroundColor: highlight)),
    TextSpan(text: corrected.substring(corrected.length - end)),
  ]);
}
