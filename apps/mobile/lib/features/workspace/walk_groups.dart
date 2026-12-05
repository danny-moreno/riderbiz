import 'dart:math' as math;

import '../postal/address_pattern.dart';
import '../postal/street_rule_e.dart' show splitStreetType;

/// RB-RUTA-042 (approved by Danny, 03/12/2026): several portals of the same
/// street delivered on foot from one stop of the van. It replaces the groups
/// drawn on the map of the reference.
///
/// - Same side (same parity): neighbours by numbering, 2-4 or 3-5-7; with
///   exact positions they must also be 60 m apart or less.
/// - Opposite sides: only by the map (exact portal position for both, 30 m or
///   less), never by numbering: in some streets portal 2 faces 9.
/// - Never across avenues, promenades, ring roads, roads, ways or industrial
///   estates. At most 3 portals. Nothing is guessed: without exact positions
///   only same-side numbering groups.
class WalkGroup {
  const WalkGroup(this.stops, this.portals, this.anchor, {required this.byNumbering});

  /// Stop ids, in route order.
  final List<String> stops;

  /// Portal numbers, sorted («1 · 3 · 5»).
  final List<String> portals;

  /// The portal where it is best to park.
  final String anchor;

  /// True when at least one pair is grouped by numbering only.
  final bool byNumbering;

  String get line => 'Aparca cerca del $anchor · A pie: ${portals.join(' · ')}'
      '${byNumbering ? ' (por numeración)' : ''}';
}

const walkMaxPortals = 3;
const walkSameSideMetres = 60.0;
const walkOppositeMetres = 30.0;

/// Street types where portals on the other side are never grouped.
const _wideStreets = {
  'AVENIDA', 'PASEO', 'RONDA', 'CARRETERA', 'VIA', 'GRAN VIA', 'AUTOVIA',
  'POLIGONO', 'BULEVAR', 'RAMBLA',
};
/// Street types narrow enough to cross on foot.
const _narrowStreets = {
  'CALLE', 'TRAVESIA', 'PLAZA', 'PLAZUELA', 'PASAJE', 'CALLEJA', 'CALLEJON',
  'COSTANILLA', 'CUESTA',
};

/// The street of a stop id: «ADDRESS:ES:31610:place:ULZAMA|7» → everything
/// before the portal.
String streetKeyOf(String stop) {
  final bar = stop.lastIndexOf('|');
  return bar < 0 ? stop : stop.substring(0, bar);
}

class _Portal {
  _Portal(this.stop, this.label, this.number, this.type, this.lat, this.lon);
  final String stop, label;
  final int number;
  final String? type;
  final double? lat, lon;
  bool get exact => lat != null && lon != null;
}

_Portal? _portalOf(String stop, List<Map<String, dynamic>> jobs) {
  final job = jobs.first;
  final p = addressPattern('${job['address'] ?? ''}');
  final number = int.tryParse(RegExp(r'^\d+').firstMatch(p.portal)?.group(0) ?? '');
  if (number == null) return null; // «s/n»: never grouped
  final type = splitStreetType(p.name).group;
  // Industrial estates come later, with their own rule (Danny, 03/12/2026).
  if (type == 'POLIGONO') return null;
  final exact = jobs.every((j) => j['positionApproximate'] != true) &&
      job['lat'] is num && job['lon'] is num;
  return _Portal(stop, p.portal.toUpperCase(), number, type,
      exact ? (job['lat'] as num).toDouble() : null,
      exact ? (job['lon'] as num).toDouble() : null);
}

double walkDistance(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLon = rad(lon2 - lon1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// Null when not neighbours; true when grouped by numbering only.
bool? _neighbours(_Portal a, _Portal b) {
  final both = a.exact && b.exact;
  final metres = both ? walkDistance(a.lat!, a.lon!, b.lat!, b.lon!) : null;
  if (a.number.isEven == b.number.isEven) {
    if ((a.number - b.number).abs() > 2) return null;
    if (metres != null && metres > walkSameSideMetres) return null;
    return metres == null;
  }
  final type = a.type ?? b.type;
  if (metres == null || type == null || _wideStreets.contains(type) ||
      !_narrowStreets.contains(type)) {
    return null;
  }
  return metres <= walkOppositeMetres ? false : null;
}

/// Groups of portals delivered on foot, following the route [order] of the
/// pending stops. [off] are stops the rider took out of a group.
List<WalkGroup> walkGroups(List<String> order, Map<String, List<Map<String, dynamic>>> byStop,
    {Set<String> off = const {}}) {
  final portals = <String, _Portal>{};
  for (final stop in order) {
    final jobs = byStop[stop];
    if (off.contains(stop) || jobs == null || jobs.isEmpty) continue;
    final portal = _portalOf(stop, jobs);
    if (portal != null) portals[stop] = portal;
  }
  final byStreet = <String, List<String>>{};
  for (final stop in order) {
    if (portals.containsKey(stop)) byStreet.putIfAbsent(streetKeyOf(stop), () => []).add(stop);
  }
  final used = <String>{};
  final groups = <WalkGroup>[];
  for (final seed in order) {
    final first = portals[seed];
    if (first == null || used.contains(seed) || byStreet[streetKeyOf(seed)]!.length < 2) continue;
    final members = [first];
    var numbering = false;
    var grew = true;
    while (grew && members.length < walkMaxPortals) {
      grew = false;
      for (final stop in byStreet[streetKeyOf(seed)]!) {
        final candidate = portals[stop];
        if (candidate == null || used.contains(stop) || members.contains(candidate)) {
          continue;
        }
        bool? link;
        for (final m in members) {
          final n = _neighbours(m, candidate);
          if (n != null) {
            link = n;
            break;
          }
        }
        if (link == null) continue;
        // Same side, the first and last portal at most 4 numbers apart.
        final sameSide = [...members, candidate].where((p) => p.number.isEven == candidate.number.isEven);
        final numbers = sameSide.map((p) => p.number);
        if (numbers.reduce(math.max) - numbers.reduce(math.min) > 4) continue;
        members.add(candidate);
        numbering = numbering || link;
        grew = true;
        if (members.length == walkMaxPortals) break;
      }
    }
    if (members.length < 2) continue;
    used.addAll(members.map((m) => m.stop));
    final sorted = [...members]..sort((a, b) => a.number.compareTo(b.number));
    groups.add(WalkGroup(
      [for (final stop in order) if (members.any((m) => m.stop == stop)) stop],
      [for (final m in sorted) m.label],
      _anchor(members, sorted),
      byNumbering: numbering,
    ));
  }
  return groups;
}

/// The portal with the least walking in total; without positions, the middle
/// one by number.
String _anchor(List<_Portal> members, List<_Portal> sorted) {
  final middle = sorted[(sorted.length - 1) ~/ 2];
  if (!members.every((m) => m.exact)) return middle.label;
  double sum(_Portal m) =>
      members.fold<double>(0, (s, o) => s + walkDistance(m.lat!, m.lon!, o.lat!, o.lon!));
  final best = members.map(sum).reduce(math.min);
  // Within 1 m of the best, the middle portal by number wins.
  final near = sorted.where((m) => sum(m) <= best + 1).toList();
  return (near.contains(middle) ? middle : near.first).label;
}

/// The route order with the portals of each group one after the other, at
/// the place of the first one. Nothing else moves.
List<String> walkOrder(List<String> order, List<WalkGroup> groups) {
  final groupOf = {for (final g in groups) for (final s in g.stops) s: g};
  final placed = <String>{};
  return [
    for (final stop in order)
      if (!placed.contains(stop))
        ...() {
          final group = groupOf[stop];
          final stops = group?.stops ?? [stop];
          placed.addAll(stops);
          return stops;
        }(),
  ];
}

/// Danny, 05-12-2026: the cards of the stop window go from the portal where
/// the van stopped outwards: parked at 2, «2, 3, 5»; parked at 5, «5, 3, 2».
///
/// [van]: the van's position; the portal nearest to it (80 m at most, exact
/// positions only) is where it parked. Without it, [anchor] (the portal
/// suggested for parking). With exact positions for every package the order
/// is by metres from that portal; otherwise by portal number. Packages of the
/// same portal keep their order, and those without a portal number go last.
List<Map<String, dynamic>> nearestFirst(List<Map<String, dynamic>> jobs,
    {({double lat, double lon})? van, String? anchor}) {
  if (jobs.length < 2) return jobs;
  int? number(Map<String, dynamic> j) => int.tryParse(
      RegExp(r'^\d+').firstMatch(addressPattern('${j['address'] ?? ''}').portal)?.group(0) ?? '');
  bool exact(Map<String, dynamic> j) =>
      j['positionApproximate'] != true && j['lat'] is num && j['lon'] is num;
  double metres(Map<String, dynamic> j, double lat, double lon) =>
      walkDistance((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble(), lat, lon);
  final allExact = jobs.every(exact);
  final anchorNumber = int.tryParse(RegExp(r'^\d+').firstMatch(anchor ?? '')?.group(0) ?? '');
  final atAnchor = anchorNumber == null ? null
      : jobs.where((j) => number(j) == anchorNumber).firstOrNull;
  Map<String, dynamic>? parked;
  if (van != null && allExact) {
    final best = jobs.map((j) => metres(j, van.lat, van.lon)).reduce(math.min);
    if (best <= 80) {
      // As near as the best (1 m): the suggested portal wins.
      final near = jobs.where((j) => metres(j, van.lat, van.lon) <= best + 1).toList();
      parked = near.contains(atAnchor) ? atAnchor : near.first;
    }
  }
  parked ??= atAnchor;
  if (parked == null) return jobs;
  final from = parked;
  final fromNumber = number(from);
  // By portal number: same side first when two portals are as far.
  double byNumber(Map<String, dynamic> j) {
    final n = number(j);
    if (n == null || fromNumber == null) return double.infinity;
    return (n - fromNumber).abs() + (n.isEven == fromNumber.isEven ? 0 : 0.5);
  }
  // By metres, to the metre; ties (same geocoded point) go by number.
  double byMetres(Map<String, dynamic> j) => !allExact || number(j) == null ? 0
      : metres(j, (from['lat'] as num).toDouble(), (from['lon'] as num).toDouble()).roundToDouble();
  final indexed = [
    for (var i = 0; i < jobs.length; i++)
      (i: i, job: jobs[i], metres: byMetres(jobs[i]), number: byNumber(jobs[i])),
  ];
  // Same portal together, in the order they came.
  indexed.sort((a, b) {
    var c = a.metres.compareTo(b.metres);
    if (c == 0) c = a.number.compareTo(b.number);
    return c != 0 ? c : a.i.compareTo(b.i);
  });
  return [for (final e in indexed) e.job];
}
