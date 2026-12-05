import 'dart:math' as math;

import 'locked_route_segmenter.dart';
import 'route_optimization_models.dart';
import 'route_optimization_port.dart';

/// Approximate order calculated on the phone when the route engine cannot be
/// reached (Danny approved, 2/12/2026). Nothing leaves the device: no server,
/// no third party.
///
/// Distances are straight lines times a street factor, so the result is
/// always presented as «orden aproximado, sin calles ni tráfico». It keeps
/// the stops the rider fixed (same segments as the engine), puts urgent stops
/// first inside each segment, and improves the order with 2-opt.
class LocalApproximateRouteAdapter implements RouteOptimizationPort {
  const LocalApproximateRouteAdapter({
    this.streetFactor = 1.3,
    this.metersPerSecond = 25 / 3.6,
  });

  /// Straight line to street distance in towns (typical detour 1.2-1.4).
  final double streetFactor;

  /// Average urban driving speed for the estimate.
  final double metersPerSecond;

  static const approximateWarning = 'approximate';

  @override
  String get providerId => 'device-approximate';

  @override
  Future<RouteCandidate> optimize(
    RouteOptimizationRequest request, {
    RouteOptimizationCancellationSignal? cancellationSignal,
  }) async {
    cancellationSignal?.throwIfCancelled();
    final stopwatch = Stopwatch()..start();
    const segmenter = LockedRouteSegmenter();
    final segmentation = segmenter.split(request);
    final stops = {for (final s in request.plan.stops) s.id: s};
    final tasks = <String, List<RouteTask>>{};
    for (final task in request.plan.pendingTasks) {
      tasks.putIfAbsent(task.stopId, () => []).add(task);
    }
    bool urgent(String id) =>
        tasks[id]!.any((t) => t.priority.index >= RoutePriority.high.index);

    final order = <String>[];
    var from = request.currentLocation;
    for (final segment in segmentation.segments) {
      cancellationSignal?.throwIfCancelled();
      final end = segment.endingLockedStopId == null
          ? null
          : stops[segment.endingLockedStopId]!.coordinate;
      final first = _route(from, [
        for (final id in segment.stopIds) if (urgent(id)) id,
      ], stops, null);
      final restStart = first.isEmpty ? from : stops[first.last]!.coordinate;
      final rest = _route(restStart, [
        for (final id in segment.stopIds) if (!urgent(id)) id,
      ], stops, end);
      order..addAll(first)..addAll(rest);
      if (segment.endingLockedStopId != null) {
        order.add(segment.endingLockedStopId!);
        from = end!;
      } else if (order.isNotEmpty) {
        from = stops[order.last]!.coordinate;
      }
    }
    segmenter.validateOrder(segmentation: segmentation, candidateOrder: order);

    final legs = <VehicleLeg>[];
    var previousId = 'CURRENT_LOCATION';
    var previous = request.currentLocation;
    var meters = 0, travel = Duration.zero, service = Duration.zero;
    for (final id in order) {
      final here = stops[id]!.coordinate;
      final distance = (_meters(previous, here) * streetFactor).round();
      final duration = Duration(seconds: (distance / metersPerSecond).round());
      legs.add(VehicleLeg(fromStopId: previousId, toStopId: id,
          distanceMeters: distance, duration: duration));
      meters += distance;
      travel += duration;
      service += tasks[id]!.fold(Duration.zero, (sum, t) => sum + t.serviceDuration);
      previousId = id;
      previous = here;
    }
    stopwatch.stop();
    return RouteCandidate(
      stopOrder: order,
      vehicleLegs: legs,
      metrics: RouteMetrics(
        distanceMeters: meters,
        travelDuration: travel,
        serviceDuration: service,
        calculationDuration: stopwatch.elapsed,
      ),
      explanation: const OptimizationExplanation(
        summary: 'Orden aproximado calculado en el móvil, sin calles ni tráfico.',
        warnings: [approximateWarning],
      ),
    );
  }

  /// Nearest neighbour from [start], then 2-opt. With [end] the route must
  /// finish next to it (the fixed stop that closes the segment).
  List<String> _route(RouteCoordinate start, List<String> ids,
      Map<String, OperationalStop> stops, RouteCoordinate? end) {
    if (ids.length < 2) return ids;
    final left = [...ids];
    final route = <String>[];
    var here = start;
    while (left.isNotEmpty) {
      left.sort((a, b) => _meters(here, stops[a]!.coordinate)
          .compareTo(_meters(here, stops[b]!.coordinate)));
      final next = left.removeAt(0);
      route.add(next);
      here = stops[next]!.coordinate;
    }
    RouteCoordinate at(int i) => i < 0
        ? start
        : i >= route.length
            ? (end ?? stops[route.last]!.coordinate)
            : stops[route[i]]!.coordinate;
    var improved = true;
    var rounds = 0;
    while (improved && rounds++ < 50) {
      improved = false;
      for (var i = 0; i < route.length - 1; i++) {
        for (var k = i + 1; k < route.length; k++) {
          // Reverse route[i..k]: compare edges (i-1,i)+(k,k+1) with (i-1,k)+(i,k+1).
          final closesOpen = k == route.length - 1 && end == null;
          final before = _meters(at(i - 1), at(i)) + (closesOpen ? 0 : _meters(at(k), at(k + 1)));
          final after = _meters(at(i - 1), at(k)) + (closesOpen ? 0 : _meters(at(i), at(k + 1)));
          if (after + 0.01 < before) {
            final reversed = route.sublist(i, k + 1).reversed.toList();
            route.replaceRange(i, k + 1, reversed);
            improved = true;
          }
        }
      }
    }
    return route;
  }

  static double _meters(RouteCoordinate a, RouteCoordinate b) {
    const r = 6371000.0;
    final dLat = (b.latitude - a.latitude) * math.pi / 180;
    final dLon = (b.longitude - a.longitude) * math.pi / 180;
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(a.latitude * math.pi / 180) * math.cos(b.latitude * math.pi / 180) *
            math.pow(math.sin(dLon / 2), 2);
    return 2 * r * math.asin(math.sqrt(h));
  }
}
