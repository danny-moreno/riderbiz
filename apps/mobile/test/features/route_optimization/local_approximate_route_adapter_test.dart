// Approximate order on the phone when the engine is unreachable (Danny
// approved, 2/12/2026). Synthetic coordinates only.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/route_optimization/local_approximate_route_adapter.dart';
import 'package:riderbiz_mobile/features/route_optimization/locked_route_optimization_adapter.dart';
import 'package:riderbiz_mobile/features/route_optimization/osrm_direct_leg_client.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_port.dart';
import 'package:riderbiz_mobile/features/route_optimization/vroom_route_optimization_adapter.dart';

const origin = RouteCoordinate(latitude: 42.8125, longitude: -1.6458);

RouteOptimizationRequest request(List<RouteCoordinate> points, {
  Set<int> locked = const {}, Set<int> urgent = const {}, List<String>? order,
}) {
  final ids = [for (var i = 0; i < points.length; i++) 'S$i'];
  return RouteOptimizationRequest(
    plan: RoutePlan(
      id: 'R',
      currentOrder: order ?? ids,
      stops: [
        for (var i = 0; i < points.length; i++)
          OperationalStop(id: ids[i], coordinate: points[i], taskIds: ['T$i'],
              isLocked: locked.contains(i)),
      ],
      tasks: [
        for (var i = 0; i < points.length; i++)
          RouteTask(id: 'T$i', stopId: ids[i], type: RouteTaskType.delivery,
              status: RouteTaskStatus.pending,
              priority: urgent.contains(i) ? RoutePriority.urgent : RoutePriority.normal,
              serviceDuration: const Duration(seconds: 60)),
      ],
    ),
    currentLocation: origin,
    departureAt: DateTime.utc(2026, 12, 2, 8),
    timeout: const Duration(seconds: 40),
    reoptimizePendingOnly: true,
  );
}

List<RouteCoordinate> synthetic(int n, int seed) {
  final random = math.Random(seed);
  return [
    for (var i = 0; i < n; i++)
      RouteCoordinate(latitude: 42.80 + random.nextDouble() * .04,
          longitude: -1.68 + random.nextDouble() * .06),
  ];
}

void main() {
  const adapter = LocalApproximateRouteAdapter();

  test('every stop once, marked approximate', () async {
    final result = await adapter.optimize(request(synthetic(30, 1)));
    expect(result.stopOrder.toSet().length, 30);
    expect(result.stopOrder.length, 30);
    expect(result.explanation.warnings, contains(LocalApproximateRouteAdapter.approximateWarning));
    expect(result.metrics.serviceDuration, const Duration(minutes: 30));
    expect(result.vehicleLegs.first.fromStopId, 'CURRENT_LOCATION');
  });

  test('a stop fixed by the rider keeps its position', () async {
    final result = await adapter.optimize(request(synthetic(12, 2), locked: {5}));
    expect(result.stopOrder[5], 'S5');
  });

  test('urgent stops go first inside their segment', () async {
    final result = await adapter.optimize(request(synthetic(10, 3), urgent: {7, 9}));
    expect(result.stopOrder.take(2).toSet(), {'S7', 'S9'});
  });

  test('a zigzag along a street is straightened', () async {
    final street = [
      for (final i in [0, 9, 1, 8, 2, 7, 3, 6, 4, 5])
        RouteCoordinate(latitude: 42.8125 + i * .001, longitude: -1.6458),
    ];
    final result = await adapter.optimize(request(street));
    expect(result.stopOrder, ['S0', 'S2', 'S4', 'S6', 'S8', 'S9', 'S7', 'S5', 'S3', 'S1']);
  });

  test('120 stops are solved on the phone in well under a second', () async {
    final result = await adapter.optimize(request(synthetic(120, 4)));
    expect(result.metrics.calculationDuration, lessThan(const Duration(seconds: 1)));
  });

  // Quality against the real engine with real streets. Runs only when the
  // local VROOM + OSRM are up (RB_ROUTE_ENGINE=1); both orders are timed on
  // the same OSRM street legs.
  test('approximate order vs VROOM on streets (60, 80, 120 stops)', () async {
    final osrm = OsrmDirectLegClient(endpoint: Uri.parse('http://127.0.0.1:5000/'));
    final engine = LockedRouteOptimizationAdapter(
      vroom: VroomRouteOptimizationAdapter(endpoint: Uri.parse('http://127.0.0.1:3000/')),
      osrm: osrm,
    );
    Future<Duration> streets(RouteOptimizationRequest r, List<String> order) async {
      final at = {for (final s in r.plan.stops) s.id: s.coordinate};
      var total = Duration.zero;
      var from = r.currentLocation;
      for (final id in order) {
        final leg = await osrm.calculate(from: from, to: at[id]!, fromStopId: 'A', toStopId: 'B', timeout: const Duration(seconds: 10));
        total += leg.duration;
        from = at[id]!;
      }
      return total;
    }
    for (final n in [60, 80, 120]) {
      final r = request(synthetic(n, n));
      final local = await adapter.optimize(r);
      final vroom = await engine.optimize(r);
      final a = await streets(r, local.stopOrder), b = await streets(r, vroom.stopOrder);
      final read = await streets(r, r.plan.currentOrder);
      // ignore: avoid_print
      print('RB_APPROX n=$n reading_min=${read.inMinutes} local_min=${a.inMinutes} vroom_min=${b.inMinutes} '
          'extra_pct=${((a.inSeconds - b.inSeconds) * 100 / b.inSeconds).toStringAsFixed(1)}');
    }
  }, skip: Platform.environment['RB_ROUTE_ENGINE'] == '1' ? false : 'needs local engine');
}
