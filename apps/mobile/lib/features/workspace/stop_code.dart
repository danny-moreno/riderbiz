/// RB-RUTA-040 P1 (approved by Danny, 30/11/2026): fixed stop ID.
///
/// The first package of a stop gets a short ID made of its load zone and a
/// number inside that zone (`A1-07`). It is stamped once and never changes:
/// not when the route is re-optimised, the street is corrected (or the
/// correction undone), the package is retried or the zone is renamed. More
/// packages of the same stop share the ID with a piece number (`A1-07·2`).
///
/// The ID holds no recipient data and never the package code (DEC-2026-008,
/// DEC-2026-009): only the zone label the rider chose and a counter.
library;

import '../postal/street_rule_e.dart' show ruleEDistance;

const stopCodeKey = 'stopCode';
const stopPieceKey = 'stopPiece';

/// Keys that identify the same physical stop before and after a street
/// correction, so a package read after a correction joins the existing ID.
Set<String> _stopKeys(Map<String, dynamic> job) => {
  if (job['stop'] is String && (job['stop'] as String).isNotEmpty)
    job['stop'] as String,
  if (job['stopBeforeCorrection'] is String &&
      (job['stopBeforeCorrection'] as String).isNotEmpty)
    job['stopBeforeCorrection'] as String,
};

String _prefix(Map<String, dynamic> job) {
  final zone = (job['zone'] as String?)?.trim() ?? '';
  return zone.isEmpty ? '' : '$zone-';
}

int? _number(String code) =>
    int.tryParse(code.substring(code.lastIndexOf('-') + 1));

/// Stamps [jobs] in place in reading order and returns the updated counters
/// of [routeId]. Jobs that already have an ID keep it untouched. Counters
/// never go backwards inside a workday, so a deleted package never frees its
/// number for another stop.
Map<String, dynamic> stampStopCodes(
  List<Map<String, dynamic>> jobs, {
  required String routeId,
  Map<String, dynamic>? counters,
}) {
  final previous = counters != null && counters['route'] == routeId
      ? Map<String, int>.from(
          (counters['zones'] as Map? ?? const {}).map(
            (k, v) => MapEntry('$k', (v as num).toInt()),
          ),
        )
      : <String, int>{};
  final next = Map<String, int>.from(previous);
  final reserved = counters != null && counters['route'] == routeId
      ? Map<String, String>.from(
          (counters['reserved'] as Map? ?? const {}).map(
            (k, v) => MapEntry('$k', '$v'),
          ),
        )
      : <String, String>{};
  final captures = counters != null && counters['route'] == routeId
      ? Map<String, String>.from(
          (counters['captures'] as Map? ?? const {}).map(
            (k, v) => MapEntry('$k', '$v'),
          ),
        )
      : <String, String>{};
  for (final job in jobs) {
    final code = job[stopCodeKey];
    if (code is! String) continue;
    final prefix = code.contains('-')
        ? code.substring(0, code.lastIndexOf('-') + 1)
        : '';
    final number = prefix.isEmpty ? int.tryParse(code) : _number(code);
    if (number != null && number > (next[prefix] ?? 0)) next[prefix] = number;
  }
  for (final job in jobs) {
    if (job[stopCodeKey] is String) continue;
    // The ID and piece said while reading are the ones the package keeps.
    final said = captures['${job['captureId']}'];
    if (said != null) {
      final cut = said.lastIndexOf('|');
      job[stopCodeKey] = said.substring(0, cut);
      job[stopPieceKey] = int.tryParse(said.substring(cut + 1)) ?? 1;
      continue;
    }
    final keys = _stopKeys(job);
    if (keys.isEmpty) continue;
    final sibling = jobs
        .where((other) => !identical(other, job) &&
            other[stopCodeKey] is String &&
            _stopKeys(other).any((k) => keys.any((m) => sameStopKey(k, m))))
        .firstOrNull;
    if (sibling != null) {
      final code = sibling[stopCodeKey] as String;
      final pieces = jobs
          .where((other) => other[stopCodeKey] == code)
          .map((other) => (other[stopPieceKey] as num?)?.toInt() ?? 1);
      job[stopCodeKey] = code;
      job[stopPieceKey] = pieces.fold<int>(0, (a, b) => a > b ? a : b) + 1;
      continue;
    }
    final booked = keys.map((k) => reserved[k]).whereType<String>().firstOrNull;
    if (booked != null) {
      job[stopCodeKey] = booked;
      job[stopPieceKey] = 1;
      continue;
    }
    final prefix = _prefix(job);
    final number = (next[prefix] ?? 0) + 1;
    next[prefix] = number;
    job[stopCodeKey] = '$prefix${number.toString().padLeft(2, '0')}';
    job[stopPieceKey] = 1;
  }
  return {
    'route': routeId,
    'zones': next,
    if (reserved.isNotEmpty) 'reserved': reserved,
    if (captures.isNotEmpty) 'captures': captures,
  };
}

/// Removes the ID of a job that moves to a new workday (a rescheduled
/// package): it gets a fresh one in the new load.
Map<String, dynamic> withoutStopCode(Map<String, dynamic> job) =>
    Map<String, dynamic>.from(job)
      ..remove(stopCodeKey)
      ..remove(stopPieceKey);

/// What the rider sees: `A1-07` for a single package, `A1-07·2` when the
/// stop has more than one package. Without [jobs] (a card that only knows its
/// own package) the piece is shown from the second package on. Null when the
/// job has no ID yet.
String? stopCodeLabel(
  Map<String, dynamic> job, [
  Iterable<Map<String, dynamic>>? jobs,
]) {
  final code = job[stopCodeKey];
  if (code is! String) return null;
  final piece = (job[stopPieceKey] as num?)?.toInt() ?? 1;
  final shared = jobs == null
      ? piece > 1
      : jobs.where((other) => other[stopCodeKey] == code).length > 1;
  return shared ? '$code·$piece' : code;
}

/// The IDs of a group of jobs at one stop, in order (normally one; two when a
/// correction merged two stops that were read apart).
List<String> stopCodesFor(Iterable<Map<String, dynamic>> jobs) => [
  ...{
    for (final job in jobs)
      if (job[stopCodeKey] is String) job[stopCodeKey] as String,
  },
];

/// RB-RUTA-040 P2: the ID is known the moment a label is saved, before the
/// load reaches the workday, so it can be announced while the rider places
/// the package. The reservation is used later by [stampStopCodes].
///
/// Labels of the same address read with small differences («Ulzama» and
/// «Ulzarna») share the ID when they have the same postcode, place and portal
/// and the street differs in 2 letters at most (the margin of DEC-2026-004).
/// Each new package of a stop gets the next piece (Danny, 1/12/2026).
({String code, int piece, Map<String, dynamic> counters}) reserveStopCodeFor({
  required String stopKey,
  required String? zone,
  required String routeId,
  String? captureId,
  Map<String, dynamic>? counters,
}) {
  final same = counters != null && counters['route'] == routeId;
  Map<String, T> read<T>(String key, T Function(Object?) cast) => same
      ? {for (final e in (counters[key] as Map? ?? const {}).entries) '${e.key}': cast(e.value)}
      : <String, T>{};
  final zones = read<int>('zones', (v) => (v as num).toInt());
  final reserved = read<String>('reserved', (v) => '$v');
  final captures = read<String>('captures', (v) => '$v');
  Map<String, dynamic> state() => {
    'route': routeId, 'zones': zones, 'reserved': reserved, 'captures': captures,
  };
  final known = captureId == null ? null : captures[captureId];
  if (known != null) {
    final cut = known.lastIndexOf('|');
    return (code: known.substring(0, cut),
        piece: int.tryParse(known.substring(cut + 1)) ?? 1, counters: state());
  }
  var code = reserved[stopKey] ??
      reserved.entries.where((e) => sameStopKey(e.key, stopKey)).map((e) => e.value).firstOrNull;
  if (code == null) {
    final prefix = _prefix({'zone': zone});
    final number = (zones[prefix] ?? 0) + 1;
    zones[prefix] = number;
    code = '$prefix${number.toString().padLeft(2, '0')}';
  }
  reserved[stopKey] = code;
  final piece = captures.values.where((v) => v.startsWith('$code|')).length + 1;
  if (captureId != null) captures[captureId] = '$code|$piece';
  return (code: code, piece: piece, counters: state());
}

/// Same postcode, place and portal, and a street at most 2 letters apart.
/// Danny, 02/12/2026: «no puede asignar otra parada a una dirección igual a
/// las demás lecturas». The street distance also ignores a street type read
/// or typed differently, and packages already stamped use the same rule.
bool sameStopKey(String a, String b) {
  if (a == b) return true;
  final pa = a.split(':'), pb = b.split(':');
  if (pa.length < 5 || pb.length < 5 || pa.first != 'ADDRESS') return false;
  for (var i = 0; i < 4; i++) {
    if (pa[i] != pb[i]) return false;
  }
  final sa = pa.sublist(4).join(':').split('|'), sb = pb.sublist(4).join(':').split('|');
  if (sa.length != 2 || sb.length != 2) return false;
  if (sa[1].isEmpty || sa[1] != sb[1]) return false;
  final na = sa[0].toLowerCase(), nb = sb[0].toLowerCase();
  if (na.length < 4 || nb.length < 4) return false;
  return _distance(na, nb) <= 2 || ruleEDistance(na.toUpperCase(), nb.toUpperCase()) <= 2;
}

int _distance(String a, String b) {
  var previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final current = [i, ...List.filled(b.length, 0)];
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      current[j] = [previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost]
          .reduce((x, y) => x < y ? x : y);
    }
    previous = current;
  }
  return previous[b.length];
}
