import '../route_optimization/route_optimization_models.dart';
import '../route_optimization/route_optimization_port.dart';
import '../workspace/native_route_engine.dart';
import '../workspace/workspace_store.dart';

/// Local rehearsal only. Real VROOM/OSRM validation remains a separate tool.
class SimulationRouteEngine extends NativeRouteEngine {
  SimulationRouteEngine({required super.database});

  /// Rehearsal times are not travel: no saving is shown (RB-RUTA-043).
  @override
  bool get measuresOrders => false;

  @override
  Future<NativeRouteProposal> propose(WorkspaceStore workspace,
    RouteCoordinate start, RouteOptimizationCancellationSignal signal) {
    if (!workspace.isSimulation) throw StateError('Simulation workspace required');
    return super.propose(workspace, start, signal);
  }

  @override
  Future<RouteCandidate> calculate(RouteOptimizationRequest input,
    RouteOptimizationCancellationSignal signal) async {
    signal.throwIfCancelled();
    return RouteCandidate(
      stopOrder: input.plan.stops.map((stop) => stop.id).toList(),
      vehicleLegs: const [],
      metrics: RouteMetrics(distanceMeters: 0, travelDuration: Duration.zero,
        serviceDuration: input.plan.tasks.fold(Duration.zero,
          (sum, task) => sum + task.serviceDuration),
        calculationDuration: Duration.zero),
      explanation: const OptimizationExplanation(
        summary: 'Orden de ensayo local; trazado y tiempos de circulación no calculados.'),
    );
  }

  @override
  Future<List<RouteCoordinate>> geometry(
    List<Map<String, dynamic>> jobs,
    List<String> order,
    RouteCoordinate start,
  ) async => [
    start,
    for (final id in order)
      RouteCoordinate(
        latitude: (jobs.firstWhere((j) => j['stop'] == id)['lat'] as num)
            .toDouble(),
        longitude: (jobs.firstWhere((j) => j['stop'] == id)['lon'] as num)
            .toDouble(),
      ),
  ];
}
