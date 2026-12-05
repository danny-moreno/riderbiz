import 'route_optimization_models.dart';
import 'route_placement.dart';

/// F5, «Mi orden habitual» (ADR-004 §6.1; Danny, 05-12-2026).
///
/// The order the rider actually delivered in is learned at the close of
/// each workday, as a sequence of streets: postcode and street, without
/// portal, floor or recipient (ADR-003, minimisation). The next day the
/// stops follow that sequence; a street never delivered before is placed
/// where it adds least. Nothing is applied without the rider.
class UsualOrder {
  const UsualOrder._();

  static const maxStreets = 400;

  /// «31001|calle mayor» from a job: postcode and street without number.
  static String? streetOf(Map job) {
    final cp = '${job['cp'] ?? ''}'.trim();
    var street = '${job['address'] ?? ''}'.toLowerCase().trim();
    street = street.replaceFirst(RegExp(r'[\s,]+(n[ºo.]?\s*)?\d.*$'), '').trim();
    if (cp.isEmpty || street.isEmpty) return null;
    return '$cp|$street';
  }

  /// The streets in the order they were delivered today, merged with the
  /// usual ones: today's go first in their order, the rest keep theirs.
  static List<String> learn(List<String> usual, List jobs) {
    final done = [
      for (final j in jobs)
        if (j is Map && j['kind'] != 'pickup' && j['status'] == 'delivered' &&
            j['completedAt'] is String)
          j,
    ]..sort((a, b) => '${a['completedAt']}'.compareTo('${b['completedAt']}'));
    final today = <String>[];
    for (final j in done) {
      final s = streetOf(j);
      if (s != null && !today.contains(s)) today.add(s);
    }
    if (today.length < 2) return usual;
    return [...today, ...usual.where((s) => !today.contains(s))].take(maxStreets).toList();
  }

  /// The stops in the usual order: streets by their place in [usual], the
  /// stops of one street nearest first, new streets placed where they add
  /// least. Null when fewer than half of the stops are on known streets.
  static List<String>? order(RouteCoordinate start, Map<String, RouteCoordinate> at,
      Map<String, String?> streetOfStop, List<String> usual) {
    final rank = {for (var i = 0; i < usual.length; i++) usual[i]: i};
    final known = [for (final id in at.keys) if (rank.containsKey(streetOfStop[id])) id];
    if (known.isEmpty || known.length * 2 < at.length) return null;
    known.sort((a, b) => rank[streetOfStop[a]]!.compareTo(rank[streetOfStop[b]]!));
    final order = <String>[];
    var here = start;
    var i = 0;
    while (i < known.length) {
      final street = streetOfStop[known[i]];
      final same = <String, RouteCoordinate>{
        for (final id in known.skip(i).takeWhile((id) => streetOfStop[id] == street)) id: at[id]!,
      };
      final part = RoutePlacement.nearestOrder(here, same);
      order.addAll(part);
      here = at[part.last]!;
      i += same.length;
    }
    final added = [for (final id in at.keys) if (!order.contains(id)) id];
    return RoutePlacement.place(start, order, added, at);
  }
}
