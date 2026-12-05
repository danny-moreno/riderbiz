import 'dart:convert';
import 'dart:io';

import '../../data/local/riderbiz_database.dart' show RiderBizDatabase;
import '../route_optimization/accepted_route_store.dart';
import '../route_optimization/local_approximate_route_adapter.dart';
import '../route_optimization/locked_route_optimization_adapter.dart';
import '../route_optimization/osrm_direct_leg_client.dart';
import '../route_optimization/route_optimization_models.dart';
import '../route_optimization/route_optimization_port.dart';
import '../route_optimization/route_placement.dart';
import '../route_optimization/zoned_route.dart';
import '../route_optimization/usual_order.dart';
import '../route_optimization/vroom_route_optimization_adapter.dart';
import 'parcel_observations.dart';
import 'workspace_store.dart';

/// RB-RUTA-043 F3: the new stops placed in the rider's order, the rest
/// unchanged. Saved only when accepted.
class NativePlacedRoute {
  NativePlacedRoute({this.usual = false, required this.order, required this.added,
    required this.metrics, required this.measured, required this.accept});
  final List<String> order;
  /// Stops that were not in the rider's order (packages coming back).
  final int added;
  /// F5: the rider's usual order (streets learned from earlier workdays)
  /// instead of today's accepted order.
  final bool usual;
  final RouteMetrics metrics;
  /// [metrics] come from the same engine as the proposal, so both compare.
  final bool measured;
  final Future<AcceptedRouteSnapshot> Function(RouteOptimizationCancellationSignal) accept;
}

/// A proposal has no persistence side effects until explicitly accepted.
class NativeRouteProposal {
  NativeRouteProposal({required this.snapshot, required this.departureAt,
    required this.acceptCandidate, this.approximate = false,
    this.baseline, this.baselineIsCurrent = false, this.placed,
    this.windows = 0, this.windowsMissed = 0, this.zoning});
  /// F6: the route by zones of the van, what it costs against the free
  /// order, and whether it is the one proposed.
  final ({List<String> zones, Duration extra, bool chosen})? zoning;
  /// F4: stops with a window noted while reading, and how many of them the
  /// proposal could not keep (expired, or no order fits them all).
  final int windows;
  final int windowsMissed;
  /// RB-RUTA-043 F1: travel of the order the proposal is compared with,
  /// measured like the proposal. Null when it could not be measured.
  final RouteMetrics? baseline;
  /// True: the rider's current order; false: delivering by nearness.
  final bool baselineIsCurrent;
  /// RB-RUTA-043 F3: only when stops come back to an accepted route.
  final NativePlacedRoute? placed;
  DateTime finishOf(RouteMetrics metrics) => departureAt.add(
    metrics.travelDuration + metrics.serviceDuration).toLocal();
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
    RouteOptimizationPort? fallback, this.travel, bool measureOrders = false})
    : _measureOrders = measureOrders && adapter == null,
      fallback = fallback ??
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
  final bool _measureOrders;
  /// Only the app's own engine measures orders with the local OSRM; engines
  /// whose metrics are not real travel (the rehearsal) say false.
  bool get measuresOrders => _measureOrders;
  /// RB-RUTA-043 F1: measures an order like the engine does. By default the
  /// local OSRM, only when the app asks for it ([measureOrders]); an injected engine without it
  /// shows no saving (its metrics would not compare).
  final Future<RouteMetrics> Function(RouteCoordinate start, List<String> order,
      Map<String, RouteCoordinate> at, Duration service)? travel;
  /// Used only when [adapter] cannot be reached or is too slow.
  final RouteOptimizationPort? fallback;
  String routeId(WorkspaceStore store) =>
      store.setup['workRouteId'] as String? ?? 'NATIVE-WORKSPACE-LOAD';
  Future<AcceptedRouteSnapshot?> load(WorkspaceStore store) =>
      AcceptedRouteStore(database).load(routeId(store));

  /// F4: an urgent delivery is placed within this time from departure.
  static const urgentWithin = Duration(minutes: 60);

  /// F4: a window noted while reading, for today, as the engine takes it.
  /// Null when the window has already ended (it is counted as missed).
  static RouteTimeWindow? noteWindow(Map job, DateTime departure) {
    final w = ParcelWindow.of(job);
    if (w == null) return null;
    final local = departure.toLocal();
    DateTime at(int minutes) =>
        DateTime(local.year, local.month, local.day, minutes ~/ 60, minutes % 60).toUtc();
    final end = at(w.to);
    // Ended, or about to: never a window the van cannot reach.
    if (!end.isAfter(departure.add(const Duration(minutes: 5)))) return null;
    final from = w.from == null ? departure : at(w.from!);
    return RouteTimeWindow(startsAt: from.isAfter(departure) ? from : departure, endsAt: end);
  }

  Future<RouteOptimizationRequest> request(
    WorkspaceStore store,
    RouteCoordinate start, {bool withNoteWindows = true}
  ) async {
    final departure = DateTime.now().toUtc();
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
          // F4: «Urgente» noted while reading counts as urgent.
          priority: job['priority'] == 'urgent' ||
                  observationTagsOf(job).contains('urgent')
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
              : withNoteWindows ? noteWindow(job, departure) ??
                  // VROOM's priority only chooses what to drop; «Urgente»
                  // is a window from now, so it goes early in the route.
                  (observationTagsOf(job).contains('urgent')
                      ? RouteTimeWindow(startsAt: departure,
                          endsAt: departure.add(urgentWithin))
                      : null)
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
      departureAt: departure,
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
        job['locked'], job['verifiedTimeWindow'], job['windowStart'], job['windowEnd'],
        job['observationTags'], job['parcelWindow']],
  ]);

  Future<NativeRouteProposal> propose(
    WorkspaceStore workspace,
    RouteCoordinate start,
    RouteOptimizationCancellationSignal signal,
  ) async {
    final fingerprint = _workloadFingerprint(workspace);
    var input = await request(workspace, start);
    final noted = workspace.jobs.where((j) => j['status'] == 'pending' &&
        (ParcelWindow.of(j) != null || observationTagsOf(j).contains('urgent')))
        .map((j) => j['stop']).toSet();
    var windowsMissed = {
      for (final j in workspace.jobs)
        if (j['status'] == 'pending' && ParcelWindow.of(j) != null &&
            noteWindow(j, input.departureAt) == null) j['stop'],
    }.length;
    RouteCandidate candidate;
    var approximate = false;
    try {
      try {
        candidate = await calculate(input, signal);
      } on RouteOptimizationFailure catch (e) {
        // F4: no order keeps every window. The route is still proposed,
        // without them, and the question says so; never a hidden failure.
        if (e.type != RouteOptimizationFailureType.incompleteSolution &&
            e.type != RouteOptimizationFailureType.invalidRequest) {
          rethrow;
        }
        if (noted.isEmpty) rethrow;
        signal.throwIfCancelled();
        input = await request(workspace, start, withNoteWindows: false);
        candidate = await calculate(input, signal);
        windowsMissed = noted.length;
      }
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
    // F6: zone by zone of the van when it costs little more (preferred, not
    // rigid). Any failure keeps the free order.
    ({List<String> zones, Duration extra, bool chosen})? zoning;
    if (windowsMissed == 0) {
      final zoneOf = <String, String>{
        for (final j in workspace.jobs)
          if (j['status'] == 'pending' && j['stop'] is String &&
              '${j['zone'] ?? ''}'.trim().isNotEmpty)
            j['stop'] as String: '${j['zone']}'.trim().toUpperCase(),
      };
      final backup = fallback;
      try {
        final zoned = await ZonedRoute.solve(input, zoneOf, (r) => approximate && backup != null
            ? backup.optimize(r, cancellationSignal: signal) : calculate(r, signal), signal);
        if (zoned != null) {
          final chosen = ZonedRoute.worthIt(zoned.candidate.metrics, candidate.metrics);
          zoning = (zones: zoned.zones, chosen: chosen,
            extra: zoned.candidate.metrics.travelDuration - candidate.metrics.travelDuration);
          if (chosen) candidate = zoned.candidate;
        }
      } on RouteOptimizationFailure catch (e) {
        if (e.type == RouteOptimizationFailureType.cancelled) rethrow;
      }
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
    Future<AcceptedRouteSnapshot> Function(RouteOptimizationCancellationSignal)
        acceptor(RouteCandidate chosen) => (acceptSignal) async {
          final accepted = AcceptedRouteStore(database);
          await database.transaction(() async {
            acceptSignal.throwIfCancelled();
            validate();
            await accepted.save(routeId: input.plan.id, candidate: chosen,
              acceptedAt: DateTime.now().toUtc());
            acceptSignal.throwIfCancelled();
            validate();
          });
          return (await accepted.load(input.plan.id))!;
        };
    // RB-RUTA-043: the order to compare with and, when stops come back to
    // the rider's order, those stops placed without moving the rest.
    final at = {for (final s in input.plan.stops) s.id: s.coordinate};
    final service = candidate.metrics.serviceDuration;
    final saved = workspace.deliveryByLocation ? null : await load(workspace);
    final current = [...?saved?.stopOrder.where(at.containsKey)];
    final added = [
      for (final id in input.plan.currentOrder)
        if (at.containsKey(id) && !current.contains(id)) id,
    ];
    // F5: with no accepted order today, the rider's usual street order.
    final usualStreets = [for (final s in (workspace.setup['usualStreets'] as List? ?? const [])) '$s'];
    final usual = current.isNotEmpty || usualStreets.isEmpty ? null : UsualOrder.order(
        input.currentLocation, at, {
          for (final j in workspace.jobs)
            if (j['stop'] is String && at.containsKey(j['stop'])) j['stop'] as String: UsualOrder.streetOf(j),
        }, usualStreets);
    final baseOrder = usual ?? (current.isEmpty
        ? RoutePlacement.nearestOrder(input.currentLocation, at)
        : RoutePlacement.place(input.currentLocation, current, added, at));
    RouteMetrics? baseline;
    try {
      baseline = approximate
          ? RoutePlacement.estimate(input.currentLocation, baseOrder, at, service)
          : await (travel ?? (measuresOrders ? _travel : null))
              ?.call(input.currentLocation, baseOrder, at, service);
    } catch (_) {
      baseline = null;
    }
    signal.throwIfCancelled();
    NativePlacedRoute? placed;
    if (usual != null || (current.isNotEmpty && added.isNotEmpty)) {
      final metrics = baseline ??
          RoutePlacement.estimate(input.currentLocation, baseOrder, at, service);
      placed = NativePlacedRoute(usual: usual != null, order: baseOrder,
        added: usual != null ? 0 : added.length,
        metrics: metrics, measured: baseline != null,
        accept: acceptor(RouteCandidate(stopOrder: baseOrder,
          vehicleLegs: const [], metrics: metrics,
          explanation: OptimizationExplanation(
            summary: usual != null ? 'Orden habitual del repartidor.'
                : 'Paradas nuevas colocadas en el orden del repartidor.'))));
    }
    return NativeRouteProposal(
      approximate: approximate,
      windows: noted.length,
      zoning: zoning,
      // The phone's approximate order puts urgent stops first but does not
      // know about windows.
      windowsMissed: approximate ? noted.length : windowsMissed,
      departureAt: input.departureAt,
      baseline: baseline,
      baselineIsCurrent: current.isNotEmpty,
      placed: placed,
      snapshot: AcceptedRouteSnapshot(routeId: input.plan.id,
        stopOrder: List.of(candidate.stopOrder), metrics: candidate.metrics,
        acceptedAt: DateTime.now().toUtc()),
      acceptCandidate: acceptor(candidate),
    );
  }

  /// RB-RUTA-043 F2: puts back the order the rider had before accepting.
  Future<void> restore(WorkspaceStore store, AcceptedRouteSnapshot previous) =>
      AcceptedRouteStore(database).save(routeId: routeId(store),
        candidate: RouteCandidate(stopOrder: previous.stopOrder,
          vehicleLegs: const [], metrics: previous.metrics,
          explanation: const OptimizationExplanation(
            summary: 'Orden anterior recuperado con «Deshacer».')),
        acceptedAt: DateTime.now().toUtc());

  /// Driving time and distance of [order] by the route engine (OSRM).
  Future<RouteMetrics> _travel(RouteCoordinate start, List<String> order,
      Map<String, RouteCoordinate> at, Duration service) async {
    final route = await _osrmRoute([start, for (final id in order) at[id]!],
      overview: false);
    return RouteMetrics(
      distanceMeters: (route['distance'] as num).round(),
      travelDuration: Duration(seconds: (route['duration'] as num).round()),
      serviceDuration: service,
      calculationDuration: Duration.zero,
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
    final route = await _osrmRoute(coordinates, overview: true);
    final points = route['geometry'] as Map;
    return (points['coordinates'] as List)
        .map(
          (p) => RouteCoordinate(
            latitude: (p[1] as num).toDouble(),
            longitude: (p[0] as num).toDouble(),
          ),
        )
        .toList();
  }

  /// First route OSRM gives through [coordinates], in order.
  Future<Map> _osrmRoute(List<RouteCoordinate> coordinates,
      {required bool overview}) async {
    if (coordinates.length > 100) {
      throw const FormatException('Demasiadas paradas para este visor local.');
    }
    final shape = overview ? 'overview=full&geometries=geojson' : 'overview=false';
    final uri = Uri.parse(
      'http://127.0.0.1:5000/route/v1/driving/${coordinates.map((p) => '${p.longitude},${p.latitude}').join(';')}?$shape&steps=false',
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
      return (data['routes'] as List).first as Map;
    } finally {
      client.close(force: true);
    }
  }
}
