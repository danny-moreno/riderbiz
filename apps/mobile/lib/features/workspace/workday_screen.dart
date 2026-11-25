import 'location_delivery.dart';
import '../../theme/riderbiz_more_menu.dart';
import 'reading_operator_selector.dart';
import '../simulation/simulation_scope.dart';
import '../simulation/simulation_capture.dart';

import 'package:riderbiz_mobile/theme/riderbiz_gradient_surfaces.dart';

import 'dart:async';
import 'dart:io' show Platform;
import '../../data/local/capture_assignment_database.dart' show CaptureAssignmentDatabase, CaptureParcel;

import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import '../../theme/riderbiz_action_spacing.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';

import '../../theme/riderbiz_palette.dart';
import '../../theme/riderbiz_logo.dart';

import '../../data/local/riderbiz_database.dart'
    show RiderBizDatabase, LogisticsOperator, OperatorTariff;
import '../daily_session/synthetic_daily_session_service.dart';
import '../route_optimization/accepted_route_store.dart';
import '../route_optimization/route_optimization_models.dart';
import '../route_optimization/route_optimization_port.dart';
import 'native_route_engine.dart';
import 'approved_ocr_capture.dart';
import 'stop_position_screen.dart';
import '../operator_settings/operator_tariff_service.dart';
import '../operator_settings/add_operator_screen.dart';

import 'workspace_components.dart';
import 'workspace_store.dart';
import '../capture_assignment/capture_assignment_controller.dart' show CaptureAssignmentController;
import 'vehicle_editor.dart';
import 'route_optimization_overlay.dart';
import 'next_stop_sheet.dart';
import 'workday_summary_screen.dart';
import 'parcel_workflow.dart';
import 'later_tariffs.dart';
import '../operator_settings/operator_rates_screen.dart';
import '../operator_identification/operator_evidence.dart' show shownOperator;
import '../postal/street_rule_e.dart' show splitStreetType;
import 'parcel_motion.dart';
import 'workday_preparation.dart';

List<Map<String, dynamic>> fiftyPackageFixture() => List.generate(50, (i) {
  final z = i % 4, s = (i ~/ 4) % 5;
  return {
    'id': i + 1,
    'kind': i >= 40 ? 'pickup' : 'delivery',
    'status': 'pending',
    'zone': '${String.fromCharCode(65 + z)}${z + 1}',
    'stop': '$z-$s',
    'address': 'Calle de Prueba ${z + 1}, ${s + 1}',
    'cp': ['31610', '31600', '31001', '31015'][z],
    'lat': 42.812 + z * .003 + s * .001,
    'lon': -1.645 + z * .003 - s * .002,
    'observationsEnabled': false,
    'observations': '',
    'fixture': true,
  };
});
bool unresolvedJob(Map<String, dynamic> job) =>
    ![
      'delivered',
      'collected',
      'cancelled',
      'rescheduled',
    ].contains(job['status']) &&
    job['resolved'] != true;

/// Pending packages of one street in one block (Danny, 23/11/2026): the
/// street once, its delivery portals, and each package's floor and operator.
/// Different streets stay separate blocks, in route order.
List<({List<String> ids, List<Map<String, dynamic>> jobs})> pendingStreetGroups(
    Iterable<String> order, Map<String, List<Map<String, dynamic>>> byStop) {
  final groups = <String, ({List<String> ids, List<Map<String, dynamic>> jobs})>{};
  for (final id in order) {
    final jobs = byStop[id];
    if (jobs == null || jobs.isEmpty) continue;
    final parts = id.split(':');
    final street = splitStreetType(addressPattern('${jobs.first['address'] ?? ''}').name).name;
    final key = parts.length >= 5 && street.isNotEmpty ? '${parts.take(4).join(':')}:$street' : id;
    final group = groups.putIfAbsent(key, () => (ids: <String>[], jobs: <Map<String, dynamic>>[]));
    group.ids.add(id);
    group.jobs.addAll(jobs);
  }
  return groups.values.toList();
}


class WorkdayScreen extends StatefulWidget {
  const WorkdayScreen({
    required this.store,
    this.captureBuilder,
    this.database,
    this.engine,
    this.initialReading = false,
    this.initialResume = false,
    this.onRepartoChanged,
    this.simulation = false,
    this.mapTileProvider,
    super.key,
  });
  final WorkspaceStore store;
  final WidgetBuilder? captureBuilder;
  final RiderBizDatabase? database;
  final NativeRouteEngine? engine;
  final bool initialReading, initialResume, simulation;
  final TileProvider? mapTileProvider;
  final ValueChanged<bool>? onRepartoChanged;
  @override
  State<WorkdayScreen> createState() => _WorkdayScreenState();
}

class _WorkdayScreenState extends State<WorkdayScreen> {
  bool _route = false, _optimizing = false, _reading = false;
  bool _byLocation = false;
  DateTime? _positionAt;
  double _positionAccuracy = double.infinity;
  Timer? _locationClock;
  bool _initialRouteWelcome = false;
  bool _operatorsReady = false, _changingOperator = false;
  List<({String id, String name})> _operators = [];

  Future<void> _loadOperators() async {
    try {
      final operators = await (_database.select(_database.logisticsOperators)
        ..where((row) => row.isActive.equals(true))).get();
      final options = [for (final operator in operators)
        (id: operator.id, name: operator.name)];
      if (!mounted) return;
      final selected = options.where((o) => o.id == widget.store.readingOperatorId).firstOrNull;
      if (options.length == 1) {
        await widget.store.selectReadingOperator(options.single.id, options.single.name);
      } else if (selected != null) {
        await widget.store.selectReadingOperator(selected.id, selected.name);
      }
      if (mounted) setState(() { _operators = options; _operatorsReady = true; });
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudieron cargar los operadores. Reintenta antes de leer.');
    }
  }

  bool get _operatorSelected => _operatorsReady &&
    _operators.any((o) => o.id == widget.store.readingOperatorId);

  Widget _operatorSelector({bool busy = false, bool compact = false}) => ReadingOperatorSelector(
    compact: compact, operators: _operators, selectedId: widget.store.readingOperatorId,
    enabled: !busy && !_changingOperator,
    onChanged: (id) async {
      try {
        await _selectReadingOperator(id);
      } catch (_) {
        if (mounted) setState(() => _error = 'No se pudo guardar el operador. Reintenta.');
      }
    });

  Future<void> _selectReadingOperator(String id) async {
    if (_changingOperator) throw StateError('Cambio en curso');
    final operator = _operators.firstWhere((o) => o.id == id);
    setState(() => _changingOperator = true);
    try {
      await widget.store.selectReadingOperator(operator.id, operator.name);
    } finally {
      if (mounted) setState(() => _changingOperator = false);
    }
  }

  bool _closing = false, _pickup = false;
  bool _handlingParcel = false, _packageSheetOpen = false;
  int? _heldPendingCount;
  final _pendingRouteAnchor = GlobalKey();
  List<Map<String, dynamic>> get _retryPackages => _jobs.where((job) =>
      unresolvedJob(job) && ['absent', 'not_collected'].contains(job['status'])).toList();
  bool get _canReviewClosure => _jobs.isNotEmpty && !widget.store.workdayClosed;
  late bool _reparto;
  bool _restoringRoute = true, _resuming = false;
  Object? _pickupCapture;
  String? _lastReadZone;
  Set<Object?> _readingIds = {};
  late Future<RouteIncomeEstimate?> _estimate;
  String? _error;
  int _cursor = 0;
  late final _database =
      widget.database ??
      RiderBizDatabase(name: SyntheticDailySessionService.databaseName);
  late final _engine = widget.engine ?? NativeRouteEngine(database: _database);
  final _mapController = MapController();
  AcceptedRouteSnapshot? _accepted;
  RouteOptimizationCancellationSignal? _signal;
  List<RouteCoordinate> _path = [];
  RouteCoordinate? _position;
  StreamSubscription<Position>? _gps;
  bool _mapReady = false;
  int _generation = 0;
  Timer? _routeRevealTimer;
  Completer<void>? _routeRevealReady;
  @override
  void initState() {
    super.initState();
    _reading = widget.initialReading;
    _reparto = widget.initialResume;
    _byLocation = widget.store.deliveryByLocation;
    _locationClock = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && _byLocation && _route) setState(() {});
    });
    if (_reading) _readingIds = _registered.map((job) => job['id']).toSet();
    if (Platform.isAndroid && !_simulation && widget.captureBuilder == null) _watchCaptures();
    _estimate = _loadEstimate();
    widget.store.addListener(_refreshPreparation);
    _restoreRoute();
    _loadOperators();
  }

  CaptureAssignmentDatabase? _captureDb;
  StreamSubscription<List<CaptureParcel>>? _captureSubscription;
  List<CaptureParcel>? _activeParcels;
  bool _captureCountError = false;
  (String, bool)? _captureDay;

  Stream<List<CaptureParcel>> _currentParcels(CaptureAssignmentDatabase db) async* {
    await reconcileCaptureLoad(db, widget.store);
    yield* db.watchActiveParcels();
  }

  void _watchCaptures() {
    final db = _captureDb ??= CaptureAssignmentDatabase();
    _captureSubscription?.cancel();
    _captureDay = (widget.store.workdayId, widget.store.workdayClosed);
    _activeParcels = null;
    _captureSubscription = _currentParcels(db).listen((parcels) {
      if (!mounted) return;
      setState(() {
        _activeParcels = parcels;
        _captureCountError = false;
        _estimate = _loadEstimate();
      });
    }, onError: (Object _) {
      if (mounted) setState(() { _activeParcels = null; _captureCountError = true; });
    });
  }

  List<Map<String, dynamic>> get _preparationJobs => _captureDb == null ? _registered
      : preparationCaptureJobs(widget.store, _activeParcels ?? const <CaptureParcel>[]);

  Future<void> _restoreRoute() async {
    try {
      if (widget.store.workdayClosed || _stops.isEmpty) return;
      final loadId = _engine.routeId(widget.store);
      final saved = await _engine.load(widget.store);
      if (mounted && loadId == _engine.routeId(widget.store)) {
        setState(() => _accepted = saved);
        if (_reparto && _canContinueRoute) {
          await _resume();
        }
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo recuperar la ruta guardada. Reintenta antes de sustituirla.',
        );
      }
    } finally {
      if (mounted) setState(() => _restoringRoute = false);
    }
  }

  @override
  void dispose() {
    widget.store.removeListener(_refreshPreparation);
    _captureSubscription?.cancel();
    final captures = _captureDb;
    if (captures != null) unawaited(captures.close());
    _endPickupCapture();
    _generation++;
    _routeRevealTimer?.cancel();
    if (_routeRevealReady?.isCompleted == false) _routeRevealReady!.complete();
    _signal?.cancel();
    _gps?.cancel();
    _locationClock?.cancel();
    _mapController.dispose();
    if (widget.database == null) unawaited(_database.close());
    super.dispose();
  }

  final _deferred = <String>{};
  List<Map<String, dynamic>> get _jobs => widget.store.jobs;

  List<Map<String, dynamic>> get _registered {
    if (!widget.store.isSimulation) return List.of(_jobs);
    final read = widget.store.setup['simulationReadIds'] as List? ?? [];
    final jobsById = {for (final job in _jobs) job['id']: job};
    return [for (final id in read.toSet()) ?jobsById[id]];
  }

  List<String> get _unlocatedStops => {
    for (final job in _jobs)
      if (job['status'] == 'pending' &&
          job['fixture'] != true &&
          job['coordinatesVerified'] != true)
        job['stop'] as String,
  }.toList();

  Future<RouteIncomeEstimate?> _loadEstimate() async {
    try {
      return await RouteIncomeEstimate.load(_database, _preparationJobs);
    } catch (_) {
      return null;
    }
  }

  void _refreshPreparation() {
    if (!mounted) return;
    if (_captureDb != null && _captureDay != (widget.store.workdayId, widget.store.workdayClosed)) {
      _watchCaptures();
    }
    if (_reading) return;
    if (_reparto) {
      setState(() {});
      return;
    }
    final estimate = _loadEstimate();
    setState(() {
      _estimate = estimate;
    });
  }

  void _startReading() {
    if (!_operatorSelected && !widget.store.isSimulation) {
      setState(() => _error = 'Selecciona un operador en el bloque de lectura.');
      return;
    }
    _readingIds = _registered.map((job) => job['id']).toSet();
    if (_pickup && !widget.store.isSimulation) {
      _pickupCapture = widget.store.beginPickupCapture();
    }
    setState(() => _reading = true);
  }

  Future<void> _addOperator() async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => AddOperatorScreen(database: _database),
    ));
    if (!mounted || saved != true) return;
    await _loadOperators();
    if (!mounted) return;
    setState(() => _estimate = _loadEstimate());
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Operador y tarifas guardados.'),
    ));
  }

  /// A label from a carrier the rider has not configured: the approved
  /// new-operator form opens with that carrier's name, and once saved it is
  /// selected so the same reading continues.
  Future<bool> _addOperatorFromReading(String suggestedName) async {
    // The operator notice is a dialog on the root navigator; the form must be
    // pushed there too, or it opens underneath it and the reader looks frozen.
    final saved = await Navigator.of(context, rootNavigator: true).push<bool>(MaterialPageRoute(
      builder: (_) => AddOperatorScreen(database: _database, initialName: suggestedName),
    ));
    if (!mounted || saved != true) return false;
    await _loadOperators();
    if (!mounted) return false;
    setState(() => _estimate = _loadEstimate());
    // Same confirmation as «Añadir operador» in Preparación de jornada.
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Operador y tarifas guardados.'),
    ));
    final key = CaptureAssignmentController.carrierKey(suggestedName);
    final added = _operators.where((o) => CaptureAssignmentController.carrierKey(o.name) == key).firstOrNull;
    if (added == null) return false;
    await _selectReadingOperator(added.id);
    return true;
  }

  void _endPickupCapture() {
    final token = _pickupCapture;
    if (token != null) widget.store.endPickupCapture(token);
    _pickupCapture = null;
  }

  Future<void> _finishReading() async {
    _endPickupCapture();
    final latest = _registered
        .where((job) => !_readingIds.contains(job['id']))
        .lastOrNull;
    final zone = latest?['zone'];
    setState(() {
      _reading = false;
      if (latest != null) {
        _lastReadZone = zone is String && zone.trim().isNotEmpty ? zone : null;
      }
      _estimate = _loadEstimate();
    });
    final day = widget.store.workdayId;
    _flowLog('finish');
    await _resolveStops(_unlocatedStops, offerNotice: false);
    // Straight on to the next step: every stop still without a portal is put
    // to the rider now (editor for missing text, notice with alternatives for
    // a street the map does not know), one after another, instead of leaving
    // them on the Preparación card. "Ahora no" skips that stop.
    final asked = <String>{};
    while (mounted && day == widget.store.workdayId && !_reading && !_route) {
      final next = _unlocatedStops.where((id) => !asked.contains(id)).firstOrNull;
      final job = next == null ? null : _pendingStop(next);
      if (next == null) break;
      asked.add(next);
      if (job == null) continue;
      if (needsStopTextReview(job)) {
        await _editStopAddress(next);
      } else {
        _notFound.add((day, next));
        await _offerStopCandidates(next);
      }
    }
    // The reader may still be closing its own routes (camera, notices) when
    // the last stop is located. Wait briefly for this page to be on top
    // instead of silently skipping the optimize question (DEC-2026-001).
    var current = await _waitUntilCurrent();
    _flowLog(_unlocatedStops.isEmpty
        ? 'route_question current=$current'
        : 'stopped unlocated=${_unlocatedStops.length}');
    if (mounted && day == widget.store.workdayId && !_reading && !_route && _unlocatedStops.isEmpty && current) {
      await _prepareRoute();
    }
  }

  Future<bool> _waitUntilCurrent() async {
    for (var i = 0; i < 40; i++) {
      if (!mounted) return false;
      if (ModalRoute.of(context)?.isCurrent ?? true) return true;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return mounted && (ModalRoute.of(context)?.isCurrent ?? true);
  }

  static const _flowDiagnostics = bool.fromEnvironment('OCR_DIAGNOSTICS');
  // Counts only: never addresses or names.
  void _flowLog(String stage) {
    if (_flowDiagnostics) {
      debugPrint('REAL_FLOW stage=$stage stops=${_stops.length} unlocated=${_unlocatedStops.length} '
          'not_found=${_notFound.length} route=$_route reading=$_reading');
    }
  }

  Map<String, dynamic>? _pendingStop(String id) => _jobs.where((job) => job['stop'] == id &&
      job['status'] == 'pending' && job['fixture'] != true && job['coordinatesVerified'] != true).firstOrNull;

  final _locating = <(String, String)>{};
  // Stops whose confirmed text the address lookup could not find.
  final _notFound = <(String, String)>{};
  // Closest addresses found when a stop could not be located, reused by the notice.
  final _candidateCache = <(String, String), List<StopCandidate>>{};
  bool _noticeOpen = false;
  Future<void> _resolveStops(List<String> ids, {bool offerNotice = true}) async {
    final day = widget.store.workdayId;
    final iterator = ids.iterator;
    final newlyNotFound = <String>[];
    Future<void> worker() async {
      while (mounted && widget.store.workdayId == day && iterator.moveNext()) {
        final id = iterator.current;
        final job = _pendingStop(id);
        final key = (day, id);
        if (job == null || needsStopTextReview(job) || !_locating.add(key)) continue;
        setState(() {});
        try {
          final text = (address: (job['address'] as String).trim(), cp: (job['cp'] as String).trim(),
              locality: (job['locality'] as String).trim());
          final country = job['country'] as String? ?? 'ES';
          final located = await locateWrittenStopDetailed(text, country);
          final point = located?.point;
          if (point != null && mounted) {
            _notFound.remove(key);
            _candidateCache.remove(key);
            await widget.store.locateStopAddress(day, id, address: text.address, cp: text.cp,
              locality: text.locality, country: country, latitude: point.latitude, longitude: point.longitude,
              approximate: located!.approximate, source: located.source);
          } else if (point == null) {
            // Starting from the read postcode, RiderBiz corrects the street by
            // itself only when one candidate leaves no doubt; otherwise the
            // rider gets the notice with the closest addresses.
            final candidates = await findStopCandidates(text, country);
            final automatic = automaticStopCorrection(candidates,
                streetListCovers: streetListCovers(text.cp, country), read: text.address, cp: text.cp,
                diagnostic: _flowDiagnostics ? debugPrint : null);
            if (automatic != null && job['autoCorrectionDeclined'] != true && mounted &&
                widget.store.workdayId == day) {
              await widget.store.autoCorrectStopAddress(day, id, fromAddress: text.address, fromCp: text.cp,
                  fromLocality: text.locality, address: automatic.address, cp: automatic.cp,
                  locality: automatic.locality, country: country,
                  latitude: automatic.point.latitude, longitude: automatic.point.longitude);
              _notFound.remove(key);
              _candidateCache.remove(key);
              // Metric of ADR-012: corrections applied vs undone (< 0,1 %).
              if (_flowDiagnostics) debugPrint('REAL_AUTOFIX applied=1');
            } else {
              _candidateCache[key] = candidates;
              if (_notFound.add(key)) newlyNotFound.add(id);
            }
          }
        } catch (_) {
          if (mounted) setState(() => _error = 'No se pudo guardar la ubicación del portal.');
        } finally {
          _locating.remove(key);
          if (mounted) setState(() {});
        }
      }
    }
    await Future.wait([for (var i = 0; i < ids.length && i < 3; i++) worker()]);
    if (offerNotice && mounted && widget.store.workdayId == day && newlyNotFound.isNotEmpty &&
        ModalRoute.of(context)?.isCurrent == true) {
      await _offerStopCandidates(newlyNotFound.first);
    }
  }

  Future<void> _undoAutoCorrection(String day, String stopId) async {
    try {
      await widget.store.undoStopAutoCorrection(day, stopId);
      if (_flowDiagnostics) debugPrint('REAL_AUTOFIX undone=1');
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo deshacer la corrección. Vuelve a intentarlo.');
      return;
    }
    if (!mounted || widget.store.workdayId != day) return;
    final key = (day, stopId);
    _notFound.add(key);
    setState(() {});
    await _offerStopCandidates(stopId);
  }

  int get _approximateStops => {
    for (final job in _jobs)
      if (job['status'] == 'pending' && job['positionApproximate'] == true) job['stop'],
  }.length;

  List<Map<String, dynamic>> get _autoCorrectedJobs {
    final seen = <String>{};
    return [
      for (final job in _jobs)
        if (job['status'] == 'pending' && job['addressAutoCorrected'] == true && seen.add(job['stop'] as String)) job,
    ];
  }

  /// Only on demand from the optimisation question: each correction on one
  /// line (read text struck through, changed letters highlighted) with
  /// Deshacer. Returns the stop the rider chose to undo, if any.
  Future<String?> _reviewAutoCorrections(BuildContext from) {
    final jobs = _autoCorrectedJobs;
    return showRiderBizGradientBottomSheet<String>(context: from, builder: (sheet) {
      final theme = Theme.of(sheet);
      final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
      return SafeArea(child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
        Text(jobs.length == 1 ? '1 calle corregida' : '${jobs.length} calles corregidas',
            style: theme.textTheme.titleMedium),
        Text('Mismo código postal, localidad y portal. Ya están en la ruta.', style: muted),
        for (final job in jobs)
          Padding(padding: const EdgeInsets.only(top: 10), child: DecoratedBox(
            decoration: BoxDecoration(border: Border.all(color: theme.colorScheme.outlineVariant),
                borderRadius: BorderRadius.circular(14)),
            child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 8, 8), child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${(job['addressBeforeCorrection'] as Map?)?['address'] ?? ''}',
                    style: muted?.copyWith(decoration: TextDecoration.lineThrough)),
                Text.rich(correctionDiff('${(job['addressBeforeCorrection'] as Map?)?['address'] ?? ''}',
                    '${job['address']}', theme.textTheme.titleSmall,
                    theme.colorScheme.secondary.withValues(alpha: .45))),
              ])),
              OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(96, 44)),
                  onPressed: () => Navigator.pop(sheet, job['stop'] as String),
                  child: const Text('Deshacer')),
            ])))),
        Padding(padding: const EdgeInsets.only(top: 12),
            child: Text('Al deshacer, esa parada vuelve a «revisar dirección» antes de calcular la ruta.',
                style: muted)),
      ]));
    });
  }


  Future<void> _reviewUnlocatedStops() async {
    final stops = _unlocatedStops;
    if (stops.isEmpty) return;
    final id = stops.length == 1 ? stops.single : await showRiderBizGradientBottomSheet<String>(
      context: context, builder: (context) => SafeArea(child: ListView(shrinkWrap: true, children: [
        for (final id in stops)
          ListTile(title: Text(_pendingStop(id)?['address'] as String? ?? 'Dirección'),
              onTap: () => Navigator.pop(context, id)),
      ])));
    if (mounted && id != null) await _editStopAddress(id);
  }

  bool get _canCloseWorkday =>
      _jobs.isNotEmpty &&
      !_jobs.any(unresolvedJob) &&
      !widget.store.workdayClosed;

  Widget _repartoMenu() => RiderBizMoreMenu(
    enabled: !_optimizing && !_closing && !_handlingParcel,
    items: [
      if (!_route) PopupMenuItem(value: _addOperator,
        child: const Text('Añadir operador')),
      // Direct access to the operators and their tariffs (Danny, 23/11/2026).
      if (!_route && widget.store.setup['role'] != 'employee') PopupMenuItem(
        key: const Key('preparation-operators'), value: _openOperators,
        child: const Text('Operadores y tarifas')),
      if (_route) PopupMenuItem(value: _openVehicle,
        child: const Text('Zonas de carga')),
      if (_route) PopupMenuItem(value: _showPreparation,
        child: const Text('Volver a preparación')),
      if (_jobs.isEmpty && widget.store.workloadHistory.isNotEmpty)
        PopupMenuItem(value: _nextWorkday,
          child: const Text('Recuperar servicios programados para hoy')),
      if (!widget.store.isSimulation) PopupMenuItem(
        key: const Key('load-fifty-simulation'),
        value: _simulation ? _fixture : _openSimulation,
        child: Text(_simulation ? 'Reiniciar simulación' : 'Abrir modo simulación')),
      if (_canReviewClosure) PopupMenuItem(key: const Key('close-workday'),
        value: _closeWorkday, child: const Text('Finalizar jornada')),
    ],
  );

  Future<void> _openOperators() async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
        builder: (_) => OperatorRatesScreen(database: _database)));
    // A tariff completed there prices the services that had none.
    if (!widget.store.isSimulation) {
      try {
        await applyLaterTariffs(widget.store, _database);
      } catch (_) {}
    }
    if (mounted) setState(() {});
  }

  void _showPreparation() {
    _generation++;
    _gps?.cancel();
    _mapReady = false;
    final estimate = _loadEstimate();
    setState(() {
      _reparto = false;
      _route = false;
      _estimate = estimate;
    });
    widget.onRepartoChanged?.call(false);
  }

  Widget _repartoWithoutMap() => Scaffold(
    appBar: AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context), title: const Text('Reparto'), actions: [_pendingShortcut(), _repartoMenu()]),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_restoringRoute)
              const Text('Recuperando ruta…')
            else if (_canCloseWorkday || (_stops.isEmpty && _retryPackages.isNotEmpty))
              _completionStatus()
            else if (_error == null)
              const Text(
                'Prepara la ruta desde Jornada para empezar el reparto.',
              ),
            if (_error case final error?) Text(error),
            if (!_restoringRoute && !_canCloseWorkday)
              TextButton(
                onPressed: _showPreparation,
                child: const Text('Ir a Preparación'),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _completionStatus() {
    final delivered = _jobs.where((job) => job['status'] == 'delivered').length;
    final deliveries = _jobs.where((job) => job['kind'] != 'pickup').length;
    return WorkPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      workHeading(_retryPackages.isEmpty ? 'Servicios del día resueltos' : 'Revisa los paquetes pendientes',
          icon: Icons.fact_check_outlined),
      Text('$delivered de $deliveries entregas efectuadas'),
      if (_retryPackages.isNotEmpty) Text('${_retryPackages.length} para intentar más tarde'),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: _closing ? null : _closeWorkday,
        child: Text(_retryPackages.isEmpty ? 'Finalizar jornada' : 'Revisar pendientes y cerrar'),
      ),
    ]));
  }

  bool get _canContinueRoute =>
      _stops.isNotEmpty && _unlocatedStops.isEmpty && (_canResume || widget.store.deliveryByLocation);

  Widget _preparationActions(BuildContext context) {
    final theme = Theme.of(context);
    final unlocated = _unlocatedStops.length;
    final pending = [for (final id in _unlocatedStops) if (_pendingStop(id) case final job?) job];
    final needsText = pending.any(needsStopTextReview);
    final allReviewed = pending.isNotEmpty && pending.every((job) => job['addressReviewed'] == true);
    bool notFoundStop(Map<String, dynamic> job) => _notFound.contains((widget.store.workdayId, job['stop'] as String));
    final notFound = pending.any(notFoundStop);
    final busy = _locating.any((key) => key.$1 == widget.store.workdayId) ||
        _searchingCandidates.any((key) => key.$1 == widget.store.workdayId);
    final canContinue = _canContinueRoute;
    return Material(
      key: const Key('workday-preparation-actions'),
      color: theme.scaffoldBackgroundColor,
      child: SafeArea(
        top: false,
        // The persistent dock already owns the system inset and its touch area.
        bottom: RiderBizActionSpacing.safeAreaBottom(context),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, RiderBizActionSpacing.bottom(context)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (unlocated > 0)
                Row(children: [
                  Expanded(child: Text(busy ? 'Localizando portales…' : needsText ? 'Faltan datos de dirección'
                      : notFound ? 'No se encuentra el portal · revisa la calle'
                      : allReviewed ? (unlocated == 1 ? 'Dirección confirmada · portal por localizar'
                          : 'Direcciones confirmadas · $unlocated portales por localizar')
                      : (unlocated == 1 ? 'Portal por localizar' : '$unlocated portales por localizar'))),
                  if (needsText || notFound)
                    TextButton(onPressed: busy ? null : () {
                      final text = pending.where(needsStopTextReview).firstOrNull;
                      // A stop the map could not find opens the notice with
                      // the closest addresses; incomplete text opens the editor.
                      if (text != null) {
                        _editStopAddress(text['stop'] as String);
                      } else {
                        _offerStopCandidates(pending.firstWhere(notFoundStop)['stop'] as String);
                      }
                    }, child: const Text('Revisar'))
                  else ...[
                    TextButton(onPressed: busy ? null : () => _resolveStops(_unlocatedStops),
                        child: const Text('Localizar')),
                    IconButton(tooltip: 'Editar dirección', icon: const Icon(Icons.edit_outlined),
                        onPressed: busy ? null : _reviewUnlocatedStops),
                  ],
                ]),
              if (_approximateStops > 0)
                Padding(padding: const EdgeInsets.only(bottom: 4), child: Row(children: [
                  const Icon(Icons.near_me_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(child: Text(_approximateStops == 1
                      ? '1 parada con posición aproximada (calle sin portal en el mapa)'
                      : '$_approximateStops paradas con posición aproximada (calle sin portal en el mapa)',
                      key: const Key('workday-approximate-stops'))),
                ])),
              FilledButton.icon(
                key: const Key('workday-prepare-route'),
                onPressed: _optimizing || _closing || _resuming
                    ? null
                    : canContinue
                    ? _resume
                    : _stops.isNotEmpty && unlocated == 0
                    ? _prepareRoute
                    : null,
                icon: const Icon(Icons.route_outlined),
                label: Text(canContinue ? 'Continuar ruta' : 'Preparar ruta'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openVehicle() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => VehicleEditor(store: widget.store, showLoad: true),
      ),
    );
    if (mounted) setState(() {});
  }

  List<String> get _stops {
    final pending = _jobs
        .where((j) => j['status'] == 'pending')
        .map((j) => j['stop'] as String)
        .toSet();
    final saved = _byLocation ? <String>[] : _accepted?.stopOrder ?? <String>[];
    return [
      ...saved.where(pending.contains),
      ...pending.where((id) => !saved.contains(id)),
    ].where((id) => !_deferred.contains(id)).toList();
  }

  bool get _simulation => widget.simulation || widget.store.isSimulation;

  Future<void> _openSimulation() async {
    final launcher = SimulationScope.maybeOf(context);
    if (launcher != null) {
      await launcher.open(context);
      return;
    }
    final demo = WorkspaceStore(memoryOnly: true)
      ..name = widget.store.name
      ..appearance = widget.store.appearance
      ..largeText = widget.store.largeText
      ..reduceMotion = widget.store.reduceMotion
      ..setup = Map<String, dynamic>.from(widget.store.setup)
      ..zones = zonesWithVehicleGeometry([
        for (var i = 0; i < 4; i++)
          {
            'id': 'DEMO-ZONE-$i',
            'label': '${String.fromCharCode(65 + i)}${i + 1}',
            'name': 'Zona de prueba ${i + 1}',
            'color': [0xFF22C8B7, 0xFFB9F227, 0xFF9AB5D9, 0xFFE7AE82][i],
            'areaIds': <String>[],
            'target': 20,
          },
      ]);
    await demo.replaceWorkload(
      fiftyPackageFixture(),
      'NATIVE-FIFTY-PACKAGE-FIXTURE-${DateTime.now().microsecondsSinceEpoch}',
    );
    await demo.startShift();
    if (!mounted) {
      demo.dispose();
      return;
    }
    try {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => WorkdayScreen(
            store: demo,
            database: _database,
            engine: widget.engine,
            simulation: true,
            mapTileProvider: widget.mapTileProvider,
          ),
        ),
      );
    } finally {
      demo.dispose();
    }
  }

  Future<void> _fixture() async {
    try {
      await widget.store.replaceWorkload(
        fiftyPackageFixture(),
        'NATIVE-FIFTY-PACKAGE-FIXTURE-${DateTime.now().microsecondsSinceEpoch}',
      );
      await widget.store.startShift();
      if (mounted) setState(() => _error = null);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo guardar la simulación.');
    }
  }

  Future<RouteCoordinate> _location() async {
    if (_jobs.isNotEmpty && _jobs.every((j) => j['fixture'] == true)) {
      _positionAt = DateTime.now();
      _positionAccuracy = 0;
      return const RouteCoordinate(latitude: 42.8125, longitude: -1.6458);
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Activa la ubicación del dispositivo.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError(
        'Se necesita permiso de ubicación para iniciar la navegación.',
      );
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    _positionAt = p.timestamp;
    _positionAccuracy = p.accuracy;
    return RouteCoordinate(latitude: p.latitude, longitude: p.longitude);
  }

  Future<void> _keepRouteMessageVisible(Stopwatch elapsed) async {
    final remaining = const Duration(milliseconds: 1200) - elapsed.elapsed;
    if (remaining <= Duration.zero || !mounted) return;
    final ready = _routeRevealReady = Completer<void>();
    _routeRevealTimer = Timer(remaining, () {
      if (!ready.isCompleted) ready.complete();
    });
    await ready.future;
    _routeRevealTimer = null;
    _routeRevealReady = null;
  }

  Future<void> _prepareRoute() async {
    if (_stops.isEmpty || _unlocatedStops.isNotEmpty || _optimizing) {
      _flowLog('route_skipped optimizing=$_optimizing');
      return;
    }
    final generation = ++_generation;
    final transitionClock = Stopwatch()..start();
    _signal?.cancel();
    final signal = _signal = RouteOptimizationCancellationSignal();
    RouteCoordinate? located;
    var retry = false;
    setState(() {
      _initialRouteWelcome = !_route && _accepted == null;
      _optimizing = true;
      _error = null;
    });
    try {
      final restored = await _engine.load(widget.store);
      if (mounted && generation == _generation) {
        setState(() => _accepted = restored);
      }
      _flowLog('route_loaded');
      final start = await _location();
      located = start;
      _flowLog('route_located');
      signal.throwIfCancelled();
      final proposal = await _engine.propose(widget.store, start, signal);
      _flowLog('route_proposed');
      await _keepRouteMessageVisible(transitionClock);
      signal.throwIfCancelled();
      if (!mounted || generation != _generation) return;
      setState(() => _optimizing = false);
      _flowLog('route_dialog');
      final finish = proposal.estimatedFinish;
      final time = '${finish.hour.toString().padLeft(2, '0')}:${finish.minute.toString().padLeft(2, '0')}';
      final optimize = await showDialog<bool>(context: context,
        builder: (context) => RiderBizGradientAlertDialog(
          title: Text('Fin de la jornada estimada para hoy: $time',
            key: const Key('route-estimated-finish')),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('¿Deseas optimizar?'),
              // One line only when RiderBiz corrected addresses by itself; it
              // never delays the answer. Review is optional.
              if (_autoCorrectedJobs.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 12), child: DecoratedBox(
                  key: const Key('route-auto-corrections'),
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12)),
                  child: Padding(padding: const EdgeInsets.only(left: 10), child: Row(children: [
                    const Icon(Icons.check_rounded, size: 18),
                    const SizedBox(width: 6),
                    Expanded(child: Text(_autoCorrectedJobs.length == 1
                        ? '1 calle corregida por RiderBiz'
                        : '${_autoCorrectedJobs.length} calles corregidas por RiderBiz')),
                    TextButton(key: const Key('route-review-corrections'), onPressed: () async {
                      final undo = await _reviewAutoCorrections(context);
                      if (undo == null || !context.mounted) return;
                      Navigator.pop(context);
                      await _undoAutoCorrection(widget.store.workdayId, undo);
                    }, child: const Text('Revisar')),
                  ])),
                )),
            ]),
          actions: [
            TextButton(key: const Key('route-decline-optimization'),
              onPressed: () => Navigator.pop(context, false),
              child: const Text('NO optimizar')),
            FilledButton(key: const Key('route-accept-optimization'),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Optimizar')),
          ],
        ));
      signal.throwIfCancelled();
      if (!mounted || generation != _generation || optimize == null) return;
      if (!optimize) {
        await widget.store.setDeliveryMode('location');
        if (!mounted || generation != _generation) return;
        setState(() {
          _byLocation = true; _route = true; _reparto = true; _reading = false;
          _position = start; _deferred.clear();
        });
        widget.onRepartoChanged?.call(true);
        _startGps();
        return;
      }
      setState(() => _optimizing = true);
      final accepted = await proposal.accept(signal);
      await widget.store.setDeliveryMode('optimized');
      List<RouteCoordinate> path = [];
      try {
        path = await _engine.geometry(_jobs, accepted.stopOrder, start);
      } catch (_) {
        if (mounted && generation == _generation) {
          setState(
            () => _error =
                'Ruta guardada. El trazado del mapa no se ha podido cargar.',
          );
        }
      }
      signal.throwIfCancelled();
      if (!mounted || generation != _generation) return;
      setState(() {
        _accepted = accepted;
        _byLocation = false;
        _path = path;
        _position = start;
        _route = true;
        _reparto = true;
        _reading = false;
        _cursor = 0;
        _deferred.clear();
      });
      widget.onRepartoChanged?.call(true);
      _startGps();
    } on RouteOptimizationFailure catch (e) {
      _flowLog('route_failed type=${e.type.name}');
      // The route engine cannot be reached (no connection) or is too slow:
      // the work never stops there. The rider delivers by location now and
      // can optimise later, or tries again.
      final offline = e.type == RouteOptimizationFailureType.unavailable ||
          e.type == RouteOptimizationFailureType.timeout;
      if (offline && located != null && mounted && generation == _generation) {
        setState(() => _optimizing = false);
        final choice = await showDialog<bool>(context: context, barrierDismissible: false,
          builder: (dialog) => RiderBizGradientAlertDialog(
            title: const Text('No se puede optimizar ahora', key: Key('route-offline')),
            content: const Text('No hay conexión con el motor de rutas. Puedes repartir por ubicación '
                'y optimizar más tarde.'),
            actions: [
              TextButton(key: const Key('route-offline-retry'),
                onPressed: () => Navigator.pop(dialog, false), child: const Text('Reintentar')),
              FilledButton(key: const Key('route-offline-location'),
                onPressed: () => Navigator.pop(dialog, true), child: const Text('Repartir por ubicación')),
            ],
          ));
        if (!mounted || generation != _generation) return;
        if (choice == true) {
          _flowLog('route_offline_location');
          await widget.store.setDeliveryMode('location');
          if (!mounted || generation != _generation) return;
          setState(() {
            _byLocation = true; _route = true; _reparto = true; _reading = false;
            _position = located; _deferred.clear();
          });
          widget.onRepartoChanged?.call(true);
          _startGps();
          return;
        }
        retry = choice == false;
        return;
      }
      if (mounted && generation == _generation) {
        setState(
          () => _error = switch (e.type) {
            RouteOptimizationFailureType.timeout =>
              'El cálculo superó el tiempo disponible. Se conserva la ruta anterior.',
            RouteOptimizationFailureType.unavailable =>
              'No hay conexión con el motor local de rutas. Se conserva la ruta anterior.',
            RouteOptimizationFailureType.cancelled =>
              'Cálculo cancelado. Se conserva la ruta anterior.',
            _ => e.message,
          },
        );
      }
    } catch (e) {
      _flowLog('route_error kind=${e.runtimeType}');
      if (mounted && generation == _generation) {
        setState(
          () => _error =
              'No se pudo iniciar el cálculo o recuperar la ubicación. La ruta anterior se conserva.',
        );
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() {
          _optimizing = false;
          if (!_route) _reading = false;
        });
        if (retry) unawaited(_prepareRoute());
      }
    }
  }

  Future<void> _resume() async {
    if (_resuming || !_canContinueRoute) return;
    final generation = ++_generation;
    setState(() => _resuming = true);
    try {
      final start = await _location();
      if (!mounted || generation != _generation) return;
      List<RouteCoordinate> path = [];
      try {
        if (!widget.store.deliveryByLocation) path = await _engine.geometry(_jobs, _stops, start);
      } catch (_) {}
      if (!mounted || generation != _generation) return;
      setState(() {
        _position = start;
        _byLocation = widget.store.deliveryByLocation;
        _path = path;
        _route = true;
        _reparto = true;
        _error = null;
      });
      widget.onRepartoChanged?.call(true);
      _startGps();
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(
          () => _error =
              'No se pudo recuperar la posición. La ruta guardada se conserva.',
        );
      }
    } finally {
      if (mounted) setState(() => _resuming = false);
    }
  }

  void _startGps() {
    if (_jobs.every((j) => j['fixture'] == true)) return;
    _gps?.cancel();
    _gps =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 10,
          ),
        ).listen(
          (p) {
            if (mounted) {
              _positionAt = p.timestamp;
              _positionAccuracy = p.accuracy;
              setState(
                () => _position = RouteCoordinate(
                  latitude: p.latitude,
                  longitude: p.longitude,
                ),
              );
            }
          },
          onError: (Object _) {
            _positionAt = null;
            if (mounted) {
              setState(
                () => _error =
                    'Se ha interrumpido la ubicación. La ruta permanece guardada.',
              );
            }
          },
        );
  }

  void _recenter() {
    final p = _position;
    if (p != null && _mapReady) {
      _mapController.move(LatLng(p.latitude, p.longitude), 15);
    }
  }

  Future<void> _editStopAddress(String stopId) async {
    final job = _pendingStop(stopId);
    if (job == null) return;
    final day = widget.store.workdayId;
    final review = await showDialog<ReviewedStop>(context: context, barrierDismissible: false,
      builder: (_) => StopAddressDialog(address: job['address'] as String? ?? '', cp: job['cp'] as String? ?? '',
        locality: job['locality'] as String? ?? '', country: job['country'] as String? ?? 'ES',
        onConfirm: (text) => widget.store.reviewStopAddress(day, stopId,
            address: text.address, cp: text.cp, locality: text.locality)));
    if (mounted && review != null && widget.store.workdayId == day) {
      // Locating again corrects by itself when there is no doubt, or opens
      // the notice with the closest addresses.
      _notFound.remove((day, stopId));
      await _resolveStops([stopId]);
    }
  }

  final _searchingCandidates = <(String, String)>{};
  /// The address the rider confirmed is not on the map: show that notice with
  /// the closest addresses. Nothing is applied until one is confirmed, and the
  /// manual editor stays available.
  Future<void> _offerStopCandidates(String stopId) async {
    final day = widget.store.workdayId;
    final job = _pendingStop(stopId);
    if (job == null || _noticeOpen || !_searchingCandidates.add((day, stopId))) return;
    final read = (address: (job['address'] as String? ?? '').trim(), cp: (job['cp'] as String? ?? '').trim(),
        locality: (job['locality'] as String? ?? '').trim());
    final country = job['country'] as String? ?? 'ES';
    List<StopCandidate> candidates;
    try {
      setState(() {});
      candidates = _candidateCache[(day, stopId)] ?? await findStopCandidates(read, country);
    } finally {
      _searchingCandidates.remove((day, stopId));
      if (mounted) setState(() {});
    }
    if (!mounted || widget.store.workdayId != day || _pendingStop(stopId) == null) return;
    // The read address itself is the only match, with its portal, in the read
    // locality: the address is right and the map position is taken from that
    // match. A notice that only repeats the read address is never shown.
    final exact = candidates.where((c) => c.distance == 0 && c.sameLocality &&
        addressPattern(c.address).portal == addressPattern(read.address).portal).toList();
    if (exact.length == 1 && candidates.where((c) => c.sameLocality).length == 1) {
      final c = exact.single;
      try {
        await widget.store.locateStopAddress(day, stopId, address: read.address, cp: read.cp,
            locality: read.locality, country: country,
            latitude: c.point.latitude, longitude: c.point.longitude);
        _notFound.remove((day, stopId));
        _candidateCache.remove((day, stopId));
        if (_flowDiagnostics) debugPrint('REAL_FLOW stage=exact_candidate_located');
      } catch (_) {
        if (mounted) setState(() => _error = 'No se pudo guardar la ubicación del portal.');
      }
      if (mounted) setState(() {});
      return;
    }
    _noticeOpen = true;
    final StopNotFoundChoice? choice;
    try {
      choice = await showDialog<StopNotFoundChoice>(context: context, barrierDismissible: false,
          builder: (_) => StopNotFoundDialog(read: read, candidates: candidates));
    } finally {
      _noticeOpen = false;
    }
    if (!mounted || choice == null || widget.store.workdayId != day) return;
    final candidate = choice.candidate;
    if (candidate == null) {
      if (choice.manual) await _editStopAddress(stopId);
      return;
    }
    try {
      await widget.store.reviewStopAddress(day, stopId,
          address: candidate.address, cp: candidate.cp, locality: candidate.locality);
      await widget.store.locateStopAddress(day, stopId, address: candidate.address, cp: candidate.cp,
          locality: candidate.locality, country: country,
          latitude: candidate.point.latitude, longitude: candidate.point.longitude);
      _notFound.remove((day, stopId));
      _candidateCache.remove((day, stopId));
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo guardar la dirección elegida. Vuelve a intentarlo.');
    }
    if (mounted) setState(() {});
  }

  bool get _canResume =>
      _accepted != null &&
      _accepted!.routeId == _engine.routeId(widget.store) &&
      _accepted!.stopOrder.toSet().containsAll(_stops);
  Future<void> _saveParcelOutcome(Object id, String outcome) async {
    final job = _jobs.firstWhere((entry) => entry['id'] == id);
    final complete = ['delivered', 'collected'].contains(outcome);
    final operators = complete && (job['fixture'] != true || widget.store.isSimulation)
        ? await (_database.select(_database.logisticsOperators)
            ..where((row) => row.isActive.equals(true))).get()
        : <LogisticsOperator>[];
    final carrier = operators.where((operator) => operator.id == job['carrierId']).firstOrNull;
    OperatorTariff? tariff;
    if (carrier != null) {
      tariff = (await OperatorTariffService(_database)
          .activeTariffsForOperator(operatorId: carrier.id)).firstOrNull;
    }
    await widget.store.recordWorkResult(id, outcome,
      retryLater: !complete,
      allowRetryOutcome: true,
      billing: {
        if (complete && (job['fixture'] != true || widget.store.isSimulation)) ...{
          'carrierId': carrier?.id,
          'carrierName': carrier?.name,
          'tariffId': tariff?.id,
          'tariffVersionSnapshot': tariff?.version,
          'unitPriceMinorSnapshot': outcome == 'collected'
              ? tariff?.pickupUnitPriceMinor : tariff?.unitPriceMinor,
          'currencySnapshot': tariff?.currency,
        },
      },
    );
    if (mounted) setState(() => _error = null);
  }

  Future<bool> _result(Object id, String outcome, {
    required GlobalKey source, required GlobalKey target,
  }) async {
    if (_handlingParcel || _closing) return false;
    final complete = ['delivered', 'collected'].contains(outcome);
    setState(() {
      _handlingParcel = true;
      _heldPendingCount = complete ? null : _retryPackages.length;
    });
    final pickup = ['collected', 'not_collected'].contains(outcome);
    try {
      final saved = await showDialog<bool>(context: context,
        builder: (_) => ParcelConfirmationDialog(
          title: complete
              ? (pickup ? '¿Confirmar recogida?' : '¿Confirmar entrega?')
              : (pickup ? '¿Recogida no efectuada?' : '¿Entrega no efectuada?'),
          message: '${parcelTitle(_jobs.firstWhere((j) => j['id'] == id, orElse: () => <String, dynamic>{}))}'
              '${complete ? '' : '\nPasará a Intentar más tarde.'}',
          successLabel: complete ? (pickup ? 'Recogida confirmada' : 'Entrega confirmada') : null,
          onConfirm: () => _saveParcelOutcome(id, outcome),
        ));
      if (saved != true) return false;
      if (!complete && mounted) {
        try {
          await sendParcelToPending(context, source: source, target: target, id: id);
        } catch (_) {
          // A visual effect can never undo or duplicate a persisted result.
        }
        if (mounted) {
          ScaffoldMessenger.of(context).removeCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            duration: Duration(milliseconds: 1400),
            content: Text('Guardado en pendientes · Intentar más tarde'),
          ));
        }
      }
      return true;
    } finally {
      if (mounted) setState(() { _handlingParcel = false; _heldPendingCount = null; });
    }
  }

  Future<void> _closeWorkday() async {
    if (_closing || _handlingParcel || !_canReviewClosure) return;
    setState(() => _closing = true);
    try {
      while (mounted) {
        final job = _jobs.where(unresolvedJob).firstOrNull;
        if (job == null) break;
        final id = job['id'] as Object;
        final pickup = job['kind'] == 'pickup';
        final resolved = await showDialog<bool>(context: context,
          builder: (_) => ParcelConfirmationDialog(
            title: 'Revisar pendiente al cierre',
            job: Map<String, dynamic>.from(job),
            message: '${parcelTitle(job)}\n${pickup ? 'La recogida' : 'El paquete'} volverá al operador si eliges Intentar otro día. El operador reasigna día y repartidor; no se programa una fecha.',
            confirmLabel: pickup ? 'Recogido' : 'Entregado',
            successLabel: pickup ? 'Recogida confirmada' : 'Entrega confirmada',
            onConfirm: () => _saveParcelOutcome(id, pickup ? 'collected' : 'delivered'),
            onReturn: () => widget.store.returnWorkJobToOperator(id),
          ));
        if (resolved != true || !mounted) return;
      }
      if (!mounted || !_canCloseWorkday) return;
      final confirmed = await showDialog<bool>(context: context,
        builder: (context) => RiderBizGradientAlertDialog(
          title: const Text('Cerrar jornada'),
          content: const Text('Se guardarán el resumen diario y el informe económico. Las devoluciones al operador cuentan como no efectuadas y no generan ingresos ni se programan para otra jornada.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false),
                child: const Text('Volver a revisar')),
            FilledButton(onPressed: () => Navigator.pop(context, true),
                child: const Text('Confirmar cierre')),
          ],
        ));
      if (confirmed != true || !mounted) return;
      await widget.store.closeWorkday();
      await _gps?.cancel();
      if (mounted) setState(() { _route = false; _reading = false; _error = null; });
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'No se pudo guardar el cierre. La jornada sigue abierta. Reintenta.');
      }
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  Future<void> _nextWorkday() async {
    try {
      await widget.store.beginNextWorkday();
      if (mounted) {
        setState(() {
          _accepted = null;
          _deferred.clear();
          _cursor = 0;
        });
        _showPreparation();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir la nueva jornada.')),
        );
      }
    }
  }

  Future<void> _afterSheetCloses(BuildContext sheetContext, VoidCallback action) async {
    final completion = ModalRoute.of(sheetContext)?.completed;
    Navigator.pop(sheetContext);
    if (completion != null) {
      await completion;
    }
    if (mounted) action();
  }

  Widget _pendingShortcut({GlobalKey? anchor, VoidCallback? onPressed}) =>
      PendingPackagesButton(
        anchorKey: anchor ?? _pendingRouteAnchor,
        count: _heldPendingCount ?? _retryPackages.length,
        onPressed: _closing || _handlingParcel ? null : onPressed ?? _pending,
      );

  Widget _observationsFor(Map<String, dynamic> job) => StatefulBuilder(
    builder: (context, update) {
      final current = _jobs.where((entry) => entry['id'] == job['id']).firstOrNull ?? job;
      return Column(children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Añadir observaciones'),
          value: current['observationsEnabled'] == true,
          onChanged: (value) async {
            try {
              await widget.store.saveWorkObservation(job['id'] as Object, enabled: value == true);
              if (context.mounted) update(() {});
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('No se pudo guardar. Reintenta.')));
              }
            }
          },
        ),
        if (current['observationsEnabled'] == true)
          _ParcelObservationEditor(
            key: ValueKey('observations-${job['id']}'),
            initialValue: current['observations'] as String? ?? '',
            onSave: (text) => widget.store.saveWorkObservation(job['id'] as Object, text: text),
          ),
      ]);
    },
  );

  void _stopDetails(String id, {bool retryOnly = false}) {
    if (_packageSheetOpen || _closing) return;
    // All packages of the street block open together, each ready to be
    // marked; the sheet stays until the last one is confirmed.
    final byStop = <String, List<Map<String, dynamic>>>{};
    for (final job in _jobs.where(unresolvedJob)) {
      byStop.putIfAbsent(job['stop'] as String, () => []).add(job);
    }
    final ids = pendingStreetGroups(byStop.keys, byStop)
        .where((g) => g.ids.contains(id)).firstOrNull?.ids.toSet() ?? {id};
    final visible = [
      for (final job in _jobs)
        if (ids.contains(job['stop']) && unresolvedJob(job) &&
            (retryOnly ? ['absent', 'not_collected'].contains(job['status'])
                : job['status'] == 'pending')) Map<String, dynamic>.from(job),
    ];
    if (visible.isEmpty) return;
    _packageSheetOpen = true;
    // Fixed when the sheet opens, so the cards do not change as they are marked.
    final mixedOperators = severalOperators(visible);
    final address = visible.first['address'] as String? ?? 'Parada';
    final pendingAnchor = GlobalKey();
    String? notice;
    showRiderBizGradientBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(duration: Duration(milliseconds: 180),
              reverseDuration: Duration(milliseconds: 100)),
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => ListenableBuilder(listenable: widget.store,
        builder: (_, _) => StatefulBuilder(
          builder: (context, update) => ParcelDetailsSheet(
            onClose: () => Navigator.pop(context),
            children: [
              Row(children: [
                Expanded(child: workHeading('Paquetes de esta parada')),
                _pendingShortcut(anchor: pendingAnchor,
                  onPressed: () => _afterSheetCloses(context, _pending)),
              ]),
              Text(address, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              if (notice != null) Semantics(liveRegion: true,
                child: Text(notice!, style: TextStyle(color: RiderBizColors.of(context).pending))),
              for (final job in visible)
                ParcelActionCard(
                  key: ValueKey('parcel-actions-${job['id']}'),
                  job: job,
                  showOperator: mixedOperators,
                  observations: _observationsFor(job),
                  onResult: (outcome, source) async {
                    update(() => notice = null);
                    final saved = await _result(job['id'] as Object, outcome,
                        source: source, target: pendingAnchor);
                    if (saved && context.mounted && ['absent', 'not_collected'].contains(outcome)) {
                      update(() => notice = 'Guardado en pendientes');
                    }
                    return saved;
                  },
                  onHandled: () {
                    if (!context.mounted) return;
                    visible.removeWhere((entry) => entry['id'] == job['id']);
                    if (visible.isNotEmpty) { update(() {}); return; }
                    Navigator.pop(context);
                    if (mounted) setState(() => _cursor = 0);
                  },
                ),
            ],
          ),
        ),
      ),
    ).whenComplete(() { _packageSheetOpen = false; });
  }

  PreferredSizeWidget _routeHeader() {
    final stopIds = {...?_accepted?.stopOrder, ..._jobs.map((job) => job['stop']).whereType<String>()};
    final unresolvedStops = _jobs.where(unresolvedJob).map((job) => job['stop']).whereType<String>().toSet();
    final resolved = stopIds.length - unresolvedStops.length;
    final colors = RiderBizColors.of(context);
    final surface = Theme.of(context).colorScheme.surface;
    final scaledLabel = MediaQuery.textScalerOf(context).scale(11);
    final progressHeight = 12 + scaledLabel * 1.2 * (scaledLabel > 15.4 ? 2 : 1);
    return AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context),
      key: const Key('reparto-compact-header'),
      automaticallyImplyLeading: false,
      leadingWidth: RiderBizHeader.leadingLogoWidth(context),
      leading: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: RiderBizHeaderLogo(backgroundColor: surface),
      ),
      title: const FittedBox(child: Text('Reparto',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
      centerTitle: true,
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      actions: [_pendingShortcut(), _repartoMenu()],
      bottom: PreferredSize(
        preferredSize: Size.fromHeight(progressHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(_simulation ? 'Jornada simulada' : 'Jornada en curso',
                        style: const TextStyle(fontSize: 11, height: 1.2)),
                  ),
                  const SizedBox(width: 8),
                  Text('$resolved/${stopIds.length} paradas',
                      key: const Key('reparto-progress-count'),
                      style: const TextStyle(fontSize: 11, height: 1.2)),
                ],
              ),
              const SizedBox(height: 3),
              LinearProgressIndicator(
                key: const Key('reparto-progress'),
                value: stopIds.isEmpty ? 0 : resolved / stopIds.length,
                minHeight: 3,
                color: colors.routeProgress,
                backgroundColor: colors.routeTrack,
                semanticsLabel: '$resolved de ${stopIds.length} paradas resueltas',
                semanticsValue: stopIds.isEmpty
                    ? '0'
                    : '${(resolved * 100 / stopIds.length).round()}',
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _streetTitle(String address) {
    final name = addressPattern(address).name;
    return name.toLowerCase().split(' ').map((w) => w.isEmpty ? w
        : const {'de', 'del', 'la', 'las', 'los', 'el', 'y'}.contains(w) ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
  }

  Widget _pendingStopEntry(String id, List<Map<String, dynamic>> jobs, {List<String>? stopIds}) {
    final retry = jobs.any((job) =>
        job['status'] == 'absent' || job['status'] == 'not_collected');
    final portals = <String>{
      for (final job in jobs) addressPattern('${job['address'] ?? ''}').portal,
    }.where((p) => p.isNotEmpty).toList()..sort((a, b) => (int.tryParse(RegExp(r'\d+').stringMatch(a) ?? '') ?? 0)
        .compareTo(int.tryParse(RegExp(r'\d+').stringMatch(b) ?? '') ?? 0));
    String count(int n) => n == 1 ? '1 paquete' : '$n paquetes';
    int inPortal(String portal) => jobs.where((j) => addressPattern('${j['address'] ?? ''}').portal == portal).length;
    // «Portal 7 · 3 paquetes» or «Portal 7 · 3 paquetes · Portal 9 · 1 paquete».
    final portalLine = portals.isEmpty ? null
        : portals.map((p) => 'Portal $p · ${count(inPortal(p))}').join('  ·  ');
    // One line per portal, floor and operator, with its number of packages.
    final lines = <String, int>{};
    for (final job in jobs) {
      final a = addressPattern('${job['address'] ?? ''}');
      final key = [
        if (portals.length > 1) 'Portal ${a.portal}',
        if (a.floor.isNotEmpty)
          doubtfulFloor(a.floor) == null ? a.floor.toUpperCase()
              : '${a.floor.toUpperCase()} (revisa el piso: ¿${doubtfulFloor(a.floor)}?)',
        shownOperator('${job['visibleBrand'] ?? job['carrierName'] ?? ''}'),
      ].where((t) => t.trim().isNotEmpty).join(' · ');
      lines[key] = (lines[key] ?? 0) + 1;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: ValueKey('reparto-pending-stop-$id'),
          onTap: () => _stopDetails(id, retryOnly: !jobs.any((job) => job['status'] == 'pending')),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_streetTitle(jobs.first['address'] as String),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      if (portalLine != null) Text(portalLine, key: ValueKey('reparto-pending-portals-$id')),
                      for (final line in lines.entries)
                        Text('${line.key.isEmpty ? 'Paquete' : line.key} · ${count(line.value)}',
                          style: Theme.of(context).textTheme.bodySmall),
                      Text(NextStopSummary.operationFor(jobs)),
                      if (retry)
                        Text('Reintento pendiente',
                            style: TextStyle(color: RiderBizColors.of(context).pending)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 56,
                  child: Text(NextStopSummary.zonesFor(jobs).join(' · '),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                const Icon(Icons.chevron_right, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _map() {
    final stops = _stops;
    final next = stops.isEmpty
        ? null
        : stops[_cursor.clamp(0, stops.length - 1)];
    final nextJobs = next == null
        ? <Map<String, dynamic>>[]
        : _jobs
              .where((j) => j['stop'] == next && j['status'] == 'pending')
              .toList();
    final pendingByStop = <String, List<Map<String, dynamic>>>{};
    for (final job in _jobs.where(unresolvedJob)) {
      pendingByStop.putIfAbsent(job['stop'] as String, () => []).add(job);
    }
    return LayoutBuilder(builder: (context, box) => Stack(
      children: [
        Positioned.fill(
          child: FlutterMap(
            key: const Key('reparto-map'),
            mapController: _mapController,
            options: MapOptions(
              initialCenter: LatLng(
                _position?.latitude ?? 42.8125,
                _position?.longitude ?? -1.6458,
              ),
              initialZoom: 14,
              onMapReady: () => _mapReady = true,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.riderbiz.riderbiz_mobile',
                tileProvider: widget.mapTileProvider,
              ),
              if (_path.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _path
                          .map((p) => LatLng(p.latitude, p.longitude))
                          .toList(),
                      strokeWidth: 5,
                      color: rbAqua,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  for (final id in _stops)
                    if (_jobs.firstWhere((j) => j['stop'] == id)['lat'] is num)
                      Marker(
                        point: LatLng(
                          (_jobs.firstWhere((j) => j['stop'] == id)['lat']
                                  as num)
                              .toDouble(),
                          (_jobs.firstWhere((j) => j['stop'] == id)['lon']
                                  as num)
                              .toDouble(),
                        ),
                        width: 40,
                        height: 40,
                        child: IconButton(
                          tooltip: 'Información de la parada',
                          onPressed: () => _stopDetails(id),
                          icon: const Icon(
                            Icons.location_on,
                            color: rbMidnight,
                          ),
                        ),
                      ),
                  if (_position != null)
                    Marker(
                      point: LatLng(_position!.latitude, _position!.longitude),
                      width: 24,
                      height: 24,
                      child: const Icon(Icons.my_location, color: Colors.blue),
                    ),
                ],
              ),
              const Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: EdgeInsets.only(top: 8, left: 12),
                  child: ColoredBox(
                    color: Colors.white,
                    child: Text(
                      '© OpenStreetMap contributors · ODbL · Direcciones: CartoCiudad © IGN',
                      style: TextStyle(fontSize: 10, color: rbMidnight),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (next != null) Positioned(
          right: 12,
          bottom: NextStopSheet.minimumHeightFor(context, box.maxWidth, nextJobs)
                  .clamp(0.0, box.maxHeight * .68) + 12,
          child: IconButton.filled(
            tooltip: 'Centrar',
            onPressed: _recenter,
            icon: const Icon(Icons.my_location),
          ),
        ),
        if (next == null && _jobs.isNotEmpty)
          Positioned(
            bottom: MediaQuery.paddingOf(context).bottom + 12,
            left: 16,
            right: 16,
            child: _completionStatus(),
          )
        else
          NextStopSheet(
            jobs: nextJobs,
            onDetails: next == null ? _pending : () => _stopDetails(next),
            children: [
              for (final group in pendingStreetGroups(<String>{...stops, ...pendingByStop.keys}, pendingByStop))
                _pendingStopEntry(group.ids.first, group.jobs, stopIds: group.ids),
            ],
          ),
      ],
    ));
  }

  Widget _locationDelivery() {
    final current = stopAtLocation(_jobs, _position,
      observedAt: _positionAt, accuracy: _positionAccuracy);
    final here = [for (final job in _jobs)
      if (current != null && job['stop'] == current && job['status'] == 'pending') job];
    final others = <String, List<Map<String, dynamic>>>{};
    for (final job in _jobs.where(unresolvedJob)) {
      final id = job['stop'] as String;
      if (id != current || job['status'] != 'pending') {
        others.putIfAbsent(id, () => []).add(job);
      }
    }
    return LayoutBuilder(builder: (context, box) => Stack(children: [
      ListView(padding: EdgeInsets.fromLTRB(16, 12, 16,
        NextStopSheet.minimumHeightFor(context, box.maxWidth, here) + 24),
        children: [
          Text('Paquetes en tu ubicación', style: Theme.of(context).textTheme.titleMedium),
          if (_stops.isEmpty) _completionStatus()
          else if (here.isEmpty) ...[
            const Padding(padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('Acércate a una dirección de entrega. Los paquetes aparecerán al disponer de una ubicación precisa y reciente.')),
            OutlinedButton.icon(onPressed: _resuming ? null : _resume,
              icon: const Icon(Icons.my_location), label: const Text('Actualizar ubicación')),
          ] else ...[
            Text(here.first['address'] as String,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            for (final job in here) ParcelActionCard(
              key: ValueKey('location-parcel-${job['id']}'), job: job,
              showOperator: severalOperators(here),
              observations: _observationsFor(job),
              onResult: (outcome, source) => _result(job['id'] as Object, outcome,
                source: source, target: _pendingRouteAnchor),
              onHandled: () { if (mounted) setState(() {}); },
            ),
          ],
          if (_error != null) Text(_error!),
        ]),
      if (others.isNotEmpty) NextStopSheet(jobs: here, locationMode: true,
        onDetails: here.isEmpty ? _pending : () => _stopDetails(current!),
        children: [for (final group in pendingStreetGroups(others.keys, others))
          _pendingStopEntry(group.ids.first, group.jobs, stopIds: group.ids)]),
    ]));
  }

  void _pending() {
    if (_packageSheetOpen || _closing) return;
    _packageSheetOpen = true;
    showRiderBizGradientBottomSheet<void>(
      context: context, isScrollControlled: true, showDragHandle: true,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(duration: Duration(milliseconds: 180),
              reverseDuration: Duration(milliseconds: 100)),
      builder: (context) => ListenableBuilder(listenable: widget.store,
        builder: (_, _) => ParcelDetailsSheet(
          onClose: () => Navigator.pop(context),
          footer: _retryPackages.isEmpty ? null : OutlinedButton.icon(
            key: const Key('pending-review-closure'),
            style: OutlinedButton.styleFrom(
              foregroundColor: RiderBizColors.of(context).finance,
              backgroundColor: Color.alphaBlend(
                RiderBizColors.of(context).finance.withValues(alpha: .07),
                Theme.of(context).colorScheme.surface),
            ).copyWith(side: WidgetStateProperty.resolveWith((states) => BorderSide(
              color: states.contains(WidgetState.focused)
                  ? RiderBizColors.of(context).focus : RiderBizColors.of(context).finance,
              width: states.contains(WidgetState.focused) ? 2 : 1))),
            onPressed: () => _afterSheetCloses(context, _closeWorkday),
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Revisar para cerrar jornada', textAlign: TextAlign.center),
          ),
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Row(children: [
                Icon(Icons.inventory_2_outlined, color: RiderBizColors.of(context).finance),
                const SizedBox(width: 12),
                Expanded(child: Text('Intentar más tarde',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600))),
              ])),
              IconButton(
                key: const Key('pending-queue-close'),
                tooltip: 'Cerrar pendientes',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ]),
            Semantics(liveRegion: true,
              child: Text('${_retryPackages.length} ${_retryPackages.length == 1 ? 'pendiente' : 'pendientes'}',
                style: TextStyle(color: RiderBizColors.of(context).finance,
                  fontWeight: FontWeight.w600))),
            const SizedBox(height: 16),
            if (_retryPackages.isEmpty) const Text('No hay paquetes para reintentar.'),
            for (final job in _retryPackages)
              Padding(padding: const EdgeInsets.only(bottom: 16),
                child: ParcelIdentityCard(job: job,
                  onRetry: () => _afterSheetCloses(context,
                    () => _stopDetails(job['stop'] as String, retryOnly: true)))),
            workNote('Solo los servicios completados generan ingresos.'),
          ],
        ),
      ),
    ).whenComplete(() { _packageSheetOpen = false; });
  }

  Future<void> _beginAfterClose() async {
    if (_resuming) {
      return;
    }
    setState(() => _resuming = true);
    try {
      final confirmed = await showDialog<bool>(context: context,
        builder: (context) => RiderBizGradientAlertDialog(
          title: const Text('¿Empezamos una nueva jornada?'),
          content: const Text('Conservaré el informe anterior en Jornadas anteriores. La nueva carga empezará por separado.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Volver')),
            FilledButton(onPressed: () => Navigator.pop(context, true),
              child: const Text('Empezar nueva jornada')),
          ],
        ));
      if (confirmed == true && mounted) {
        await _nextWorkday();
      }
    } finally {
      if (mounted) {
        setState(() => _resuming = false);
      }
    }
  }

  Widget _closedPreparation(Map<String, dynamic> closure) => Scaffold(
    key: const Key('closed-workday-preparation'),
    appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context), title: const Text('Preparación de jornada')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      WorkPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Icon(Icons.check_circle_outline, color: RiderBizColors.of(context).delivered, size: 40),
        const SizedBox(height: 12),
        workHeading('Tu jornada anterior está guardada'),
        const Text('Puedes consultar el informe o preparar una nueva jornada.'),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
            builder: (_) => WorkdaySummaryScreen(summary: closure,
              employee: widget.store.setup['role'] == 'employee',
              history: widget.store.workdayClosures,
              onFixUnpriced: (reportContext) => fixUnpricedFromReport(reportContext, widget.store, _database,
                  closure['id'] as String, replaceReport: true)))),
          icon: const Icon(Icons.fact_check_outlined), label: const Text('Ver informe de jornada')),
        const SizedBox(height: 16),
        FilledButton.icon(key: const Key('begin-next-workday'),
          onPressed: _resuming ? null : _beginAfterClose,
          icon: const Icon(Icons.add_road),
          label: Text(_resuming ? 'Preparando…' : 'Nueva jornada')),
      ])),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final closure = widget.store.currentWorkdayClosure;
    if (closure != null) {
      if (!_reparto) {
        return _closedPreparation(closure);
      }
      return WorkdaySummaryScreen(
        summary: closure,
        employee: widget.store.setup['role'] == 'employee',
        history: widget.store.workdayClosures,
        onFixUnpriced: (reportContext) async {
          await fixUnpricedFromReport(reportContext, widget.store, _database, closure['id'] as String,
              replaceReport: false);
          if (mounted) setState(() {});
        },
      );
    }
    if (_reparto && !_route) return _repartoWithoutMap();
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _endPickupCapture();
      },
      child: Scaffold(
        bottomNavigationBar: _route || _reading
            ? null
            : _preparationActions(context),
        appBar: _route
            ? _routeHeader()
            : _reading && widget.captureBuilder == null && _operatorSelected
            ? null
            : AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context),
                title: Text(
                  _reading ? 'Lectura de paquetes' : 'Preparación de jornada',
                ),
                actions: [
                  _repartoMenu(),
                  if (_reading)
                    IconButton(
                      tooltip: 'Finalizar lectura',
                      onPressed: _finishReading,
                      icon: const Icon(Icons.check_circle_outline),
                    ),
                ],
              ),
        body: Stack(
          children: [
            if (_route)
              _byLocation ? _locationDelivery() : _map()
            else if (_reading)
              widget.store.isSimulation
                  ? SimulationCapture(
                      store: widget.store,
                      pickup: _pickup,
                      onFinished: _finishReading,
                    )
                  : widget.captureBuilder == null
                  ? !_operatorsReady
                    ? Center(child: _error == null ? const CircularProgressIndicator()
                      : TextButton(onPressed: _loadOperators, child: const Text('Reintentar operadores')))
                    : !_operatorSelected
                    ? ListView(padding: const EdgeInsets.all(20), children: [
                        const Text('Elige el operador para empezar la lectura.'),
                        _operatorSelector(),
                        if (_operators.isEmpty) FilledButton(
                          onPressed: _addOperator, child: const Text('Añadir operador')),
                        if (_error != null) Text(_error!),
                      ])
                    : ApprovedOcrCapture(
                      captureDatabase: _captureDb,
                      workspace: widget.store,
                      operatorSelectorBuilder: (busy) => _operatorSelector(busy: busy, compact: true),
                      operatorChangePending: () => _changingOperator,
                      operators: _operators,
                      onSelectOperator: _selectReadingOperator,
                      onAddOperator: _addOperatorFromReading,
                      onFinished: _finishReading,
                    )
                  : Builder(builder: widget.captureBuilder!)
            else
              ListView(
                padding: const EdgeInsets.all(20),
                children: spaceWorkChildren([
                  if (_simulation)
                    const Text(
                      'SIMULACIÓN · DATOS FICTICIOS',
                      key: Key('simulation-mode-label'),
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  WorkdayPreparationOverview(
                    pickup: _pickup,
                    onKindChanged: (value) => setState(() => _pickup = value),
                    onScan: _startReading,
                    operatorSelector: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _operatorSelector(),
                        if (_operatorsReady && _operators.isEmpty && !widget.store.isSimulation)
                          const Text('Añade tu operador desde Más para empezar a leer.'),
                        if (!_operatorsReady && _error != null)
                          TextButton(onPressed: _loadOperators, child: const Text('Reintentar operadores')),
                      ]),
                    onAddOperator: _addOperator,
                    registered: _preparationJobs,
                    countsReady: _captureDb == null || _activeParcels != null,
                    lastZone: _lastReadZone,
                    estimate: _estimate,
                    onVehicle: _openVehicle,
                  ),
                  if (_captureCountError) TextButton(onPressed: _watchCaptures,
                      child: const Text('Reintentar el recuento de la carga')),
                  if (_error != null) Text(_error!),
                ]),
              ),
            if (_route && _error != null)
              Positioned(
                top: MediaQuery.paddingOf(context).top + 140,
                left: 16,
                right: 16,
                child: Material(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(_error!),
                  ),
                ),
              ),
            if (_optimizing) RouteOptimizationOverlay(initialRoute: _initialRouteWelcome),
          ],
        ),
      ),
    );
  }
}

class _ParcelObservationEditor extends StatefulWidget {
  const _ParcelObservationEditor({
    super.key,
    required this.initialValue,
    required this.onSave,
  });
  final String initialValue;
  final Future<void> Function(String) onSave;
  @override
  State<_ParcelObservationEditor> createState() =>
      _ParcelObservationEditorState();
}

class _ParcelObservationEditorState extends State<_ParcelObservationEditor> {
  late final _controller = TextEditingController(text: widget.initialValue);
  bool _saving = false;
  String? _message;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      await widget.onSave(_controller.text);
      if (mounted) setState(() => _message = 'Observaciones guardadas');
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'No se pudo guardar. Reintenta antes de cerrar.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextField(
        controller: _controller,
        decoration: const InputDecoration(
          labelText: 'Ubicación o incidencia (opcional)',
        ),
        maxLength: 250,
        onChanged: (_) {
          if (_message != null) setState(() => _message = null);
        },
        onSubmitted: (_) => _save(),
      ),
      const SizedBox(height: 12),
      TextButton.icon(
        onPressed: _saving ? null : _save,
        icon: const Icon(Icons.save_outlined),
        label: Text(_saving ? 'Guardando…' : 'Guardar observaciones'),
      ),
      if (_message != null) Text(_message!),
    ],
  );
}
