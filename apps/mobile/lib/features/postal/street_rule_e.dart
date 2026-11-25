import 'postal_resolver.dart' show normalizePostalName;
import 'address_pattern.dart' show addressPattern;
import 'street_types.dart';

/// Rule E (ADR-012): a misread street is accepted during the reading only
/// when one candidate leaves no doubt. Distances are in letters after
/// normalising (upper case, no accents, no signs, no street type).

String _plain(String v) => normalizePostalName(v).toUpperCase()
    .replaceAll(RegExp(r'[^A-Z0-9/ ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

/// The street type read on a label, if any, and the remaining name. Only a
/// non-ambiguous form gives a type; an ambiguous one is removed but gives none.
({String? group, String name, String withFirstToken}) splitStreetType(String street) {
  final raw = normalizePostalName(street).toUpperCase().trim();
  final tokens = raw.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  if (tokens.isEmpty) return (group: null, name: '', withFirstToken: '');
  String? group;
  var start = 0, end = tokens.length;
  final first = streetTypeForms[tokens.first] ?? streetTypeForms[tokens.first.replaceAll(RegExp(r'[./]+$'), '')];
  // «C/Mayor» written together.
  if (first == null && RegExp(r'^[A-Z]{1,4}[./]').hasMatch(tokens.first)) {
    final head = RegExp(r'^([A-Z]{1,4}[./])').firstMatch(tokens.first)![1]!;
    final form = streetTypeForms[head];
    if (form != null && !form.after) {
      tokens[0] = tokens.first.substring(head.length);
      if (!form.ambiguous) group = form.group;
    }
  } else if (first != null && !first.after && tokens.length > 1) {
    start = 1;
    if (!first.ambiguous) group = first.group;
  }
  final last = streetTypeForms[tokens.last];
  if (last != null && last.after && end - start > 1) {
    end -= 1;
    if (!last.ambiguous) group ??= last.group;
  }
  String clean(Iterable<String> t) => _plain(t.join(' ')).replaceAll(RegExp(r'[0-9]'), '').replaceAll(' ', '');
  return (group: group, name: clean(tokens.sublist(start, end)), withFirstToken: clean(tokens.sublist(0, end)));
}

int _distance(String a, String b) {
  var previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final current = List<int>.filled(b.length + 1, i);
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      final x = previous[j] + 1, y = current[j - 1] + 1, z = previous[j - 1] + cost;
      current[j] = x < y ? (x < z ? x : z) : (y < z ? y : z);
    }
    previous = current;
  }
  return previous[b.length];
}

/// Distance from the read street to an official street: minimum over its
/// language variants («Villava/Atarrabia»-style «/» in INE names) and over
/// the read name with and without its first token (CAMINO REAL, PLAZA DE TOROS).
int ruleEDistance(String read, String official) {
  final r = splitStreetType(read);
  var best = 1 << 20;
  for (final variant in official.split('/')) {
    final o = splitStreetType(variant.trim());
    for (final a in {r.name, r.withFirstToken}) {
      for (final b in {o.name, o.withFirstToken}) {
        if (a.isEmpty || b.isEmpty) continue;
        final d = _distance(a, b);
        if (d < best) best = d;
      }
    }
  }
  return best;
}

/// Why rule E accepted or sent to the notice (metadata only, for diagnostics).
enum RuleEOutcome { accepted, noCandidate, tooFar, noMargin, repeatedName, lowConfidence }

/// Picks the official street for [read] among [streets] (the official streets
/// of the read postcode that have the read portal), or returns why not.
({String? street, RuleEOutcome outcome, int distance, int margin}) ruleEChoose(String read, Iterable<String> streets) {
  final r = splitStreetType(read);
  // A reading with too few letters cannot be told apart reliably.
  if (r.name.length < 4) return (street: null, outcome: RuleEOutcome.lowConfidence, distance: -1, margin: -1);
  final scored = <({String street, int d, String bare, String? group})>[];
  final seen = <String>{};
  for (final s in streets) {
    final o = splitStreetType(s.split('/').first);
    final key = '${o.group}|${o.name}';
    if (!seen.add(key)) continue;
    scored.add((street: s, d: ruleEDistance(read, s), bare: o.name, group: o.group));
  }
  if (scored.isEmpty) return (street: null, outcome: RuleEOutcome.noCandidate, distance: -1, margin: -1);
  scored.sort((a, b) => a.d.compareTo(b.d));
  var best = scored.first;
  if (best.d > 2) return (street: null, outcome: RuleEOutcome.tooFar, distance: best.d, margin: -1);
  // The same name with another street type in the postcode (Calle / Plaza
  // Mayor): the type only breaks the tie when it was read exactly and is
  // not ambiguous; otherwise the rider decides.
  final sameName = scored.where((s) => s.bare == best.bare).toList();
  if (sameName.length > 1) {
    // Variant L1p (ADR-012): the read type breaks the tie only if removing
    // that token improves the distance (it really was a type, not part of the name).
    final typeHelps = r.group != null && _distance(r.name, best.bare) < _distance(r.withFirstToken, best.bare);
    final typed = sameName.where((s) => typeHelps && s.group == r.group).toList();
    if (typed.length != 1) {
      return (street: null, outcome: RuleEOutcome.repeatedName, distance: best.d, margin: 0);
    }
    best = typed.single;
  }
  final others = scored.where((s) => s.bare != best.bare);
  final second = others.isEmpty ? null : others.first;
  final margin = second == null ? 99 : second.d - best.d;
  if (margin < 2) return (street: null, outcome: RuleEOutcome.noMargin, distance: best.d, margin: margin);
  return (street: best.street, outcome: RuleEOutcome.accepted, distance: best.d, margin: margin);
}

/// The part of an address that identifies a stop: the street name without
/// its type, spacing or signs, and the portal. «C. Ulzama 23, 1D», «Calle
/// Ulzama 23 1D» and «CALLE ULZAMA, 23» are one stop; floor and door are not
/// part of the stop (same entrance).
String canonicalStopStreet(String street) {
  final p = addressPattern(street);
  return '${splitStreetType(p.name).name}|${p.portal.toUpperCase()}';
}
