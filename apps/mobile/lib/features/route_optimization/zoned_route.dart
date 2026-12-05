import 'route_optimization_models.dart';
import 'route_optimization_port.dart';
import 'route_placement.dart';

/// F6 (DEC-2026-001 DEC-005, Gestión adaptativa §8; Danny, 05-12-2026).
///
/// Sectorisation is preferred, not rigid: the route goes zone by zone of the
/// van (the rider empties one zone before the next one) when that costs at
/// most [tolerance] or [toleranceShare] more than the free order. Otherwise
/// the free order is proposed and the question says what zoning would cost.
class ZonedRoute {
  const ZonedRoute._();

  static const tolerance = Duration(minutes: 5);
  static const toleranceShare = 0.05;

  /// Zoning is chosen when it adds no more than the tolerance.
  static bool worthIt(RouteMetrics zoned, RouteMetrics free) {
    final extra = zoned.travelDuration - free.travelDuration;
    final share = Duration(
        seconds: (free.travelDuration.inSeconds * toleranceShare).round());
    return extra <= (share > tolerance ? share : tolerance);
  }

  /// Order of the zones by their centres: every order for up to 6 zones,
  /// nearest next beyond that.
  static List<String> zoneOrder(
      RouteCoordinate start, Map<String, RouteCoordinate> centres) {
    final zones = centres.keys.toList()..sort();
    if (zones.length <= 1) return zones;
    double length(List<String> order) {
      var total = 0.0;
      var here = start;
      for (final z in order) {
        total += RoutePlacement.meters(here, centres[z]!);
        here = centres[z]!;
      }
      return total;
    }

    if (zones.length <= 6) {
      List<String>? best;
      var bestLength = double.infinity;
      void permute(List<String> done, List<String> left) {
        if (left.isEmpty) {
          final l = length(done);
          if (l < bestLength) {
            bestLength = l;
            best = [...done];
          }
          return;
        }
        for (final z in left) {
          permute([...done, z], [...left]..remove(z));
        }
      }

      permute([], zones);
      return best!;
    }
    return RoutePlacement.nearestOrder(start, centres);
  }

  /// One calculation per zone, each starting where the previous one ended.
  /// Null when zoning does not apply: fewer than 2 zones, a stop without
  /// zone, or a stop the rider fixed.
  static Future<({RouteCandidate candidate, List<String> zones})?> solve(
    RouteOptimizationRequest input,
    Map<String, String> zoneOfStop,
    Future<RouteCandidate> Function(RouteOptimizationRequest) calculate,
    RouteOptimizationCancellationSignal signal,
  ) async {
    final plan = input.plan;
    if (plan.stops.any((s) => s.isLocked || zoneOfStop[s.id] == null)) {
      return null;
    }
    final byZone = <String, List<OperationalStop>>{};
    for (final stop in plan.stops) {
      byZone.putIfAbsent(zoneOfStop[stop.id]!, () => []).add(stop);
    }
    if (byZone.length < 2) return null;
    final centres = {
      for (final e in byZone.entries)
        e.key: RouteCoordinate(
          latitude: e.value.fold(0.0, (s, x) => s + x.coordinate.latitude) / e.value.length,
          longitude: e.value.fold(0.0, (s, x) => s + x.coordinate.longitude) / e.value.length,
        ),
    };
    final zones = zoneOrder(input.currentLocation, centres);
    final order = <String>[];
    final legs = <VehicleLeg>[];
    var meters = 0;
    var travel = Duration.zero, service = Duration.zero, waiting = Duration.zero;
    var from = input.currentLocation;
    var departure = input.departureAt;
    final clock = Stopwatch()..start();
    for (final zone in zones) {
      signal.throwIfCancelled();
      final stops = byZone[zone]!;
      final ids = {for (final s in stops) ...s.taskIds};
      final part = await calculate(RouteOptimizationRequest(
        plan: RoutePlan(
          id: plan.id,
          currentOrder: [for (final id in plan.currentOrder) if (stops.any((s) => s.id == id)) id],
          stops: stops,
          tasks: [for (final t in plan.tasks) if (ids.contains(t.id)) t],
        ),
        currentLocation: from,
        departureAt: departure,
        timeout: input.timeout,
        reoptimizePendingOnly: input.reoptimizePendingOnly,
      ));
      order.addAll(part.stopOrder);
      legs.addAll(part.vehicleLegs);
      meters += part.metrics.distanceMeters;
      travel += part.metrics.travelDuration;
      service += part.metrics.serviceDuration;
      waiting += part.metrics.waitingDuration;
      departure = departure.add(part.metrics.travelDuration +
          part.metrics.serviceDuration + part.metrics.waitingDuration);
      from = stops.firstWhere((s) => s.id == part.stopOrder.last).coordinate;
    }
    return (
      zones: zones,
      candidate: RouteCandidate(
        stopOrder: order,
        vehicleLegs: legs,
        metrics: RouteMetrics(
          distanceMeters: meters,
          travelDuration: travel,
          serviceDuration: service,
          waitingDuration: waiting,
          calculationDuration: clock.elapsed,
        ),
        explanation: OptimizationExplanation(
            summary: 'Ruta por zonas de carga: ${zones.join(' → ')}.'),
      ),
    );
  }
}
