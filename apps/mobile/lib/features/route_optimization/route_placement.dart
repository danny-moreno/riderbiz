import 'dart:math' as math;

import 'route_optimization_models.dart';

/// RB-RUTA-043 (Danny, 05-12-2026).
///
/// F1: the order a proposal is compared with, so the question of optimising
/// says what it saves. F3: packages that come back to the route are placed in
/// the rider's order without moving the rest.
///
/// Pure and on the phone: no data leaves the device.
class RoutePlacement {
  const RoutePlacement._();

  /// Below this, optimising is not worth changing the rider's order.
  static const relevantSaving = Duration(minutes: 5);

  /// Same model as the approximate route (RB-RUTA-040 §9).
  static const streetFactor = 1.3;
  static const metersPerSecond = 25 / 3.6;

  static double meters(RouteCoordinate a, RouteCoordinate b) {
    const r = 6371000.0;
    final dLat = (b.latitude - a.latitude) * math.pi / 180;
    final dLon = (b.longitude - a.longitude) * math.pi / 180;
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(a.latitude * math.pi / 180) *
            math.cos(b.latitude * math.pi / 180) *
            math.pow(math.sin(dLon / 2), 2);
    return 2 * r * math.asin(math.sqrt(h));
  }

  /// What «NO optimizar» does when there is no route yet: the nearest stop
  /// each time, from where the rider is.
  static List<String> nearestOrder(
      RouteCoordinate start, Map<String, RouteCoordinate> at) {
    final left = [...at.keys];
    final order = <String>[];
    var here = start;
    while (left.isNotEmpty) {
      var best = 0;
      for (var i = 1; i < left.length; i++) {
        if (meters(here, at[left[i]]!) < meters(here, at[left[best]]!)) best = i;
      }
      final next = left.removeAt(best);
      order.add(next);
      here = at[next]!;
    }
    return order;
  }

  /// Each of [added] goes where it adds the fewest metres to [current]; the
  /// stops of [current] keep their order.
  static List<String> place(RouteCoordinate start, List<String> current,
      List<String> added, Map<String, RouteCoordinate> at) {
    final order = [...current];
    for (final id in added) {
      final here = at[id]!;
      var best = order.length;
      var cost = double.infinity;
      for (var i = 0; i <= order.length; i++) {
        final previous = i == 0 ? start : at[order[i - 1]]!;
        final next = i == order.length ? null : at[order[i]]!;
        final extra = meters(previous, here) +
            (next == null ? 0 : meters(here, next) - meters(previous, next));
        if (extra < cost - 0.01) {
          cost = extra;
          best = i;
        }
      }
      order.insert(best, id);
    }
    return order;
  }

  /// Travel of [order] estimated on the phone: straight lines times the
  /// street factor at an urban speed.
  static RouteMetrics estimate(RouteCoordinate start, List<String> order,
      Map<String, RouteCoordinate> at, Duration service) {
    var total = 0.0;
    var here = start;
    for (final id in order) {
      total += meters(here, at[id]!) * streetFactor;
      here = at[id]!;
    }
    return RouteMetrics(
      distanceMeters: total.round(),
      travelDuration: Duration(seconds: (total / metersPerSecond).round()),
      serviceDuration: service,
      calculationDuration: Duration.zero,
    );
  }
}

/// What a proposal saves against another order, as the rider reads it.
String savingLine(RouteMetrics proposal, RouteMetrics other,
    {required String against, String lead = 'Ahorras',
    String none = 'Optimizar apenas ahorra tiempo'}) {
  final saved = other.travelDuration - proposal.travelDuration;
  if (saved < RoutePlacement.relevantSaving) return '$none frente a $against';
  final km = (other.distanceMeters - proposal.distanceMeters) / 1000;
  final kmText = km >= 0.1
      ? ' y ${km.toStringAsFixed(1).replaceAll('.', ',')} km'
      : '';
  return '$lead ${(saved.inSeconds / 60).round()} min$kmText frente a $against';
}

bool savesEnough(RouteMetrics proposal, RouteMetrics other) =>
    other.travelDuration - proposal.travelDuration >= RoutePlacement.relevantSaving;
