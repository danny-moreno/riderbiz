import 'dart:convert';
import 'dart:io';

import '../../data/local/riderbiz_database.dart' show RiderBizDatabase;
import '../route_optimization/accepted_route_store.dart';
import '../route_optimization/local_approximate_route_adapter.dart';
import '../route_optimization/locked_route_optimization_adapter.dart';
import '../route_optimization/osrm_direct_leg_client.dart';
import '../route_optimization/route_optimization_models.dart';
import '../route_optimization/route_optimization_port.dart';
import '../route_optimization/vroom_route_optimization_adapter.dart';
import 'workspace_store.dart';

/// A proposal has no persistence side effects until explicitly accepted.
class NativeRouteProposal {
  NativeRouteProposal({required this.snapshot, required this.departureAt,
    required this.acceptCandidate, this.approximate = false});
  final AcceptedRouteSnapshot snapshot;
  /// Calculated on the phone because the route engine could not be reached:
  /// straight lines, no streets or traffic (Danny approved, 2/12/2026).
  final bool approximate;
  final DateTime departureAt;
  final Future<AcceptedRouteSnapshot> Function(RouteOptimizationCancellationSignal) acceptCandidate;
  DateTime get estimatedFinish => departureAt.add(
    snapshot.metrics.travelDuration + snapshot.metrics.serviceDuration).toLocal();
  Future<AcceptedRouteSnapshot> accept(RouteOptimizationCancellationSignal signal) => acceptCandidate(signal);
}

class NativeRouteEngine {
  NativeRouteEngine({required this.database, RouteOptimizationPort? adapter,
    RouteOptimizationPort? fallback})
    : fallback = fallback ??
          (adapter == null ? const LocalApproximateRouteAdapter() : null),
      adapter =
          adapter ??
          LockedRouteOptimizationAdapter(
            vroom: VroomRouteOptimizationAdapter(
              endpoint: Uri.parse('http://127.0.0.1:3000/'),
            ),
            osrm: OsrmDirectLegClient(
              endpoint: Uri.parse('http://127.0.0.1:5000/'),
            ),
          );
  final RiderBizDatabase database;
  final RouteOptimizationPort adapter;
  /// Used only when [adapter] cannot be reached or is too slow.
  final RouteOptimizationPort? fallback;
  String routeId(WorkspaceStore store) =>
      store.setup['workRouteId'] as String? ?? 'NATIVE-WORKSPACE-LOAD';
  Future<AcceptedRouteSnapshot?> load(WorkspaceStore store) =>
      AcceptedRouteStore(database).load(routeId(store));

  Future<RouteOptimizationRequest> request(
    WorkspaceStore store,
    RouteCoordinate start,
  ) async {
    final jobs = store.jobs.where((j) => j['status'] == 'pending').toList();
    if (jobs.isEmpty) {
      throw const RouteOptimizationFailure(
        type: RouteOptimizationFailureType.invalidRequest,
        message: 'No hay paquetes pendientes para calcular.',
      );
    }
    for (final job in jobs) {
      final lat = job['lat'], lon = job['lon'];
      if ((job['fixture'] != true && job['coordinatesVerified'] != true) ||
          lat is! num ||
          lon is! num ||
          !lat.isFinite ||
          !lon.isFinite ||
          lat.abs() > 90 ||
          lon.abs() > 180) {
        throw const RouteOptimizationFailure(
          type: RouteOptimizationFailureType.invalidRequest,
          message: 'Hay direcciones sin coordenadas verificadas. Ubica esas paradas antes de calcular; no se usa el centro del código postal.',
        );
      }
    }
    final ids = jobs.map((j) => j['stop'] as String).toSet();
    final saved = await load(store);
    final order = [
      ...?saved?.stopOrder.where(ids.contains),
      ...ids.where((id) => !(saved?.stopOrder.contains(id) ?? false)),
    ];
    final tasks = [
      for (final job in jobs)
        RouteTask(
          id: job['id'].toString(),
          stopId: job['stop'] as String,
          type: job['kind'] == 'pickup'
              ? RouteTaskType.pickup
              : RouteTaskType.delivery,
          status: RouteTaskStatus.pending,
          priority: job['priority'] == 'urgent'
              ? RoutePriority.urgent
              : RoutePriority.normal,
          serviceDuration: Duration(
            seconds: job['serviceSeconds'] as int? ?? 60,
          ),
          timeWindow: job['verifiedTimeWindow'] == true
              ? RouteTimeWindow(
                  startsAt: DateTime.parse(job['windowStart'] as String),
                  endsAt: DateTime.parse(job['windowEnd'] as String),
                )
              : null,
        ),
    ];
    final stops = [
      for (final id in ids)
        OperationalStop(
          id: id,
          coordinate: RouteCoordinate(
            latitude: (jobs.firstWhere((j) => j['stop'] == id)['lat'] as num)
                .toDouble(),
            longitude: (jobs.firstWhere((j) => j['stop'] == id)['lon'] as num)
                .toDouble(),
          ),
          taskIds: tasks.where((t) => t.stopId == id).map((t) => t.id).toList(),
          isLocked: jobs.any((j) => j['stop'] == id && j['locked'] == true),
        ),
    ];
    return RouteOptimizationRequest(
      plan: RoutePlan(
        id: routeId(store),
        currentOrder: order,
        stops: stops,
        tasks: tasks,
      ),
      currentLocation: start,
      departureAt: DateTime.now().toUtc(),
      timeout: const Duration(seconds: 40),
      reoptimizePendingOnly: true,
    );
  }

  Future<RouteCandidate> calculate(RouteOptimizationRequest input,
    RouteOptimizationCancellationSignal signal) =>
      adapter.optimize(input, cancellationSignal: signal);

  String _workloadFingerprint(WorkspaceStore workspace) => jsonEncode([
    routeId(workspace),
    for (final job in workspace.jobs.where((j) => j['status'] == 'pending'))
      [job['id'], job['stop'], job['kind'], job['status'], job['lat'], job['lon'],
        job['coordinatesVerified'], job['serviceSeconds'], job['priority'],
        job['locked'], job['verifiedTimeWindow'], job['windowStart'], job['windowEnd']],
  ]);

  Future<NativeRouteProposal> propose(
    WorkspaceStore workspace,
    RouteCoordinate start,
    RouteOptimizationCancellationSignal signal,
  ) async {
    final fingerprint = _workloadFingerprint(workspace);
    final input = await request(workspace, start);
    RouteCandidate candidate;
    var approximate = false;
    try {
      candidate = await calculate(input, signal);
    } on RouteOptimizationFailure catch (e) {
      final backup = fallback;
      if (backup == null || (e.type != RouteOptimizationFailureType.unavailable &&
          e.type != RouteOptimizationFailureType.timeout)) {
        rethrow;
      }
      signal.throwIfCancelled();
      candidate = await backup.optimize(input, cancellationSignal: signal);
      approximate = true;
    }
    signal.throwIfCancelled();
    final expected = input.plan.stops.map((s) => s.id).toSet();
    if (candidate.stopOrder.length != expected.length ||
        candidate.stopOrder.toSet().length != expected.length ||
        !candidate.stopOrder.toSet().containsAll(expected)) {
      throw const RouteOptimizationFailure(
        type: RouteOptimizationFailureType.incompleteSolution,
        message: 'La solución no incluye todas las paradas. Se conserva la ruta anterior.');
    }
    void validate() {
      signal.throwIfCancelled();
      if (_workloadFingerprint(workspace) != fingerprint || workspace.workdayClosed) {
        throw const RouteOptimizationFailure(
          type: RouteOptimizationFailureType.invalidRequest,
          message: 'La carga ha cambiado. Calcula de nuevo antes de aceptar.');
      }
    }
    validate();
    return NativeRouteProposal(
      approximate: approximate,
      departureAt: input.departureAt,
      snapshot: AcceptedRouteSnapshot(routeId: input.plan.id,
        stopOrder: List.of(candidate.stopOrder), metrics: candidate.metrics,
        acceptedAt: DateTime.now().toUtc()),
      acceptCandidate: (acceptSignal) async {
        final accepted = AcceptedRouteStore(database);
        await database.transaction(() async {
          acceptSignal.throwIfCancelled();
          validate();
          await accepted.save(routeId: input.plan.id, candidate: candidate,
            acceptedAt: DateTime.now().toUtc());
          acceptSignal.throwIfCancelled();
          validate();
        });
        return (await accepted.load(input.plan.id))!;
      },
    );
  }

  // Preserve the existing API for non-interactive callers.
  Future<AcceptedRouteSnapshot> optimize(WorkspaceStore workspace,
    RouteCoordinate start, RouteOptimizationCancellationSignal signal) async =>
      (await propose(workspace, start, signal)).accept(signal);

  Future<List<RouteCoordinate>> geometry(
    List<Map<String, dynamic>> jobs,
    List<String> order,
    RouteCoordinate start,
  ) async {
    final coordinates = [
      start,
      ...order.map((id) {
        final j = jobs.firstWhere((j) => j['stop'] == id);
        return RouteCoordinate(
          latitude: (j['lat'] as num).toDouble(),
          longitude: (j['lon'] as num).toDouble(),
        );
      }),
    ];
    if (coordinates.length > 100) {
      throw const FormatException('Demasiadas paradas para este visor local.');
    }
    final uri = Uri.parse(
      'http://127.0.0.1:5000/route/v1/driving/${coordinates.map((p) => '${p.longitude},${p.latitude}').join(';')}?overview=full&geometries=geojson&steps=false',
    );
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..findProxy = (_) => 'DIRECT';
    try {
      final response = await (await client.getUrl(uri))
          .close()
          .timeout(const Duration(seconds: 20));
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 20))) {
        bytes.addAll(chunk);
        if (bytes.length > 4 * 1024 * 1024) {
          throw const FormatException('Respuesta de mapa demasiado grande.');
        }
      }
      if (response.statusCode != 200) {
        throw const FormatException('No se pudo cargar el trazado.');
      }
      final data = jsonDecode(utf8.decode(bytes)) as Map;
      if (data['code'] != 'Ok') {
        throw const FormatException('OSRM no devolvió un recorrido.');
      }
      final points = ((data['routes'] as List).first as Map)['geometry'] as Map;
      return (points['coordinates'] as List)
          .map(
            (p) => RouteCoordinate(
              latitude: (p[1] as num).toDouble(),
              longitude: (p[0] as num).toDouble(),
            ),
          )
          .toList();
    } finally {
      client.close(force: true);
    }
  }
}
