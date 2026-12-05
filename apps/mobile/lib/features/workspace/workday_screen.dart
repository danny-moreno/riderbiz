import 'location_delivery.dart';
import '../../theme/riderbiz_more_menu.dart';
import 'reading_operator_selector.dart';
import '../simulation/simulation_scope.dart';
import '../simulation/simulation_capture.dart';

import 'package:riderbiz_mobile/theme/riderbiz_gradient_surfaces.dart';

import 'dart:async';
import 'dart:math' as math;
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
import '../route_optimization/load_advice.dart';
import 'load_advice_view.dart';
import '../route_optimization/route_placement.dart';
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
import 'accounts_screen.dart';
import 'accounts_snapshot.dart' show AccountsPeriod;
import 'expense_editor.dart';
import 'vat_estimate.dart';
import 'workday_summary.dart' show deliveredAtPoint;
import '../operator_identification/pickup_networks.dart';
import 'parcel_workflow.dart';
import 'next_stop_announcement.dart';
import 'walk_groups.dart';
import 'load_announcement.dart' show RiderVoice;
import 'later_tariffs.dart';
import '../operator_settings/operator_rates_screen.dart';
import '../operator_identification/operator_evidence.dart' show shownOperator;
import '../postal/street_rule_e.dart' show splitStreetType;
import 'parcel_motion.dart';
import 'workday_preparation.dart';
import '../navigation_handoff/arrival_notifications.dart';
import '../navigation_handoff/maps_overlay.dart';
import '../navigation_handoff/navigator_audio.dart';
import '../simulation/simulated_gps.dart';
import '../navigation_handoff/navigation_app.dart';
import '../navigation_handoff/navigation_launcher.dart';
import '../navigation_handoff/stop_arrival.dart';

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
      deliveredAtPoint,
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
    this.navigationLauncher,
    this.arrivalNotifications,
    this.mapsOverlay,
    this.simulatedGps,
    this.navigatorAudio,
    super.key,
  });
  final WorkspaceStore store;
  final WidgetBuilder? captureBuilder;
  final RiderBizDatabase? database;
  final NativeRouteEngine? engine;
  final bool initialReading, initialResume, simulation;
  final TileProvider? mapTileProvider;
  final ValueChanged<bool>? onRepartoChanged;
  /// RB-NAV-001: sustituibles en pruebas; por defecto Google Maps/Waze y
  /// avisos locales.
  final NavigationLauncher? navigationLauncher;
  final ArrivalNotifications? arrivalNotifications;
  /// RB-NAV-002: avisos encima de Maps; sustituible en pruebas.
  final MapsOverlay? mapsOverlay;
  /// RB-SIM-003: GPS simulado por calles (builds de pruebas); sustituible.
  final SimulatedGps? simulatedGps;

  /// Danny, 05-12-2026: whether the navigator is talking (tests replace it).
  final NavigatorAudio? navigatorAudio;
  @override
  State<WorkdayScreen> createState() => _WorkdayScreenState();
}

class _WorkdayScreenState extends State<WorkdayScreen> with WidgetsBindingObserver {
  // RB-NAV-001 (aprobado por Danny, 04-12-2026): «Empezar reparto» /
  // «Navegar», aviso de llegada que abre la parada y apertura de la
  // siguiente parada tras resolver la actual.
  late final NavigationLauncher _navigator = widget.navigationLauncher ??
      NavigationLauncher(opener: const UrlLauncherOpener(),
          platform: Platform.isIOS ? NavigationPlatform.ios : NavigationPlatform.android);
  late final ArrivalNotifications _notices =
      widget.arrivalNotifications ?? LocalArrivalNotifications();
  final _arrivals = ArrivalNoticeGate();
  // RB-NAV-002 (diseño aprobado por Danny, 05-12-2026): avisos encima de Maps.
  late final MapsOverlay _overlay = widget.mapsOverlay ?? PlatformMapsOverlay();
  /// Parada que abre la tarjeta, la franja o la burbuja (solo en memoria).
  String? _overlayStop;
  /// Última velocidad del GPS (m/s); negativa si no se conoce.
  double _speed = -1;
  /// La tarjeta espera a bajar de 10 km/h; si el GPS deja de dar posiciones
  /// (la furgoneta parada no recorre los 10 m del filtro), se muestra igual.
  Timer? _arrivalWait, _arrivalVoiceWait;

  /// Under 2 km/h by the GPS. Without speed, 4 s without moving decide.
  bool get _vanStopped => _speed >= 0 && _speed < MapsOverlayContent.stoppedSpeed;
  Completer<void>? _resumed;
  /// The rider tapped «Empezar reparto» in this workday: GPS keeps running
  /// with Maps in front and the next stop opens by itself.
  bool _navigationStarted = false;
  bool _foreground = true, _navigating = false;
  Set<String> _navigationStops = {};
  Timer? _autoNavigateTimer;
  String? _autoNavigateLabel;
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
  final _departure = DepartureWatch();
  final _arrivalVoiced = <String>{};
  // One change per install (RB-QA-001): built off until its own install.
  static const _nextStopVoice = bool.fromEnvironment('NEXT_STOP_VOICE', defaultValue: true);
  final _voice = RiderVoice();
  late final _database =
      widget.database ??
      RiderBizDatabase(name: SyntheticDailySessionService.databaseName);
  late final _engine = widget.engine ?? NativeRouteEngine(database: _database, measureOrders: true);
  final _mapController = MapController();
  AcceptedRouteSnapshot? _accepted;
  RouteOptimizationCancellationSignal? _signal;
  List<RouteCoordinate> _path = [];
  RouteCoordinate? _position;
  StreamSubscription<Position>? _gps;
  Timer? _virtualRoute;
  bool _mapReady = false;
  int _generation = 0;
  Timer? _routeRevealTimer;
  Completer<void>? _routeRevealReady;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _overlay.listen(_openOverlay);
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
    WidgetsBinding.instance.removeObserver(this);
    _autoNavigateTimer?.cancel();
    _hideUndo();
    _arrivalWait?.cancel();
    _arrivalVoiceWait?.cancel();
    unawaited(_overlay.hide());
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
    _virtualRoute?.cancel();
    _stopRoadGps();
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
      return await RouteIncomeEstimate.load(_database, _preparationJobs,
          vatRate: VatEstimate.rateForAreas(widget.store.setup['areas']));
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
      builder: (_) => AddOperatorScreen(database: _database, store: widget.store),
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
      builder: (_) => AddOperatorScreen(database: _database, initialName: suggestedName, store: widget.store),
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
        builder: (_) => OperatorRatesScreen(database: _database, store: widget.store)));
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
    _endNavigation();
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
    final delivered = _jobs.where((job) => ['delivered', deliveredAtPoint].contains(job['status'])).length;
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
    final pending = [for (final id in _unlocatedStops) ?_pendingStop(id)];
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

  List<String> get _baseStops {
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

  /// RB-RUTA-042: groups of portals delivered on foot from one stop.
  List<WalkGroup> _walkGroupsFor(List<String> order) {
    final byStop = <String, List<Map<String, dynamic>>>{};
    for (final job in _jobs.where((j) => j['status'] == 'pending')) {
      byStop.putIfAbsent(job['stop'] as String, () => []).add(job);
    }
    return walkGroups(order, byStop, off: widget.store.walkOff);
  }

  List<WalkGroup> get _walkGroups => _byLocation ? const [] : _walkGroupsFor(_baseStops);

  /// The portals of a group come one after the other in the route.
  List<String> get _stops {
    final base = _baseStops;
    return _byLocation ? base : walkOrder(base, _walkGroupsFor(base));
  }

  /// The stops shown together as the next one: its group on foot, or itself.
  List<String> _walkStopsOf(String stop) =>
      _walkGroups.where((g) => g.stops.contains(stop)).firstOrNull?.stops ?? [stop];

  /// «Desagrupar» on the next stop (Danny, 05-12-2026): all its portals
  /// leave the group in one touch.
  Future<void> _ungroup(String stop) async {
    final group = _walkGroups.where((g) => g.stops.contains(stop)).firstOrNull;
    if (group == null) return;
    await widget.store.takeOutOfWalk(group.stops);
    debugPrint('REAL_FLOW stage=walk_ungroup portals=${group.stops.length} size=${group.stops.length}');
    if (mounted) setState(() {});
  }

  /// One touch on a package card: «Desagrupar» takes its portal out (the
  /// whole group when only one portal would be left); «Agrupar» puts it
  /// back, with the portals it was grouped with. Null when neither applies.
  ParcelWalkToggle? _walkToggleOf(String stop) {
    if (_byLocation) return null;
    final group = _walkGroups.where((g) => g.stops.contains(stop)).firstOrNull;
    if (group != null) {
      return (grouped: true, onPressed: () async {
        final left = group.stops.where((id) => id != stop).length;
        await widget.store.takeOutOfWalk(left < 2 ? group.stops : [stop]);
        debugPrint('REAL_FLOW stage=walk_ungroup portals=1 size=${group.stops.length}');
        if (mounted) setState(() {});
      });
    }
    final off = widget.store.walkOff;
    if (!off.contains(stop)) return null;
    // Back with the portals of its street that were also taken out.
    final street = streetKeyOf(stop);
    final back = {for (final id in off) if (streetKeyOf(id) == street) id};
    final byStop = <String, List<Map<String, dynamic>>>{};
    for (final job in _jobs.where((j) => j['status'] == 'pending')) {
      byStop.putIfAbsent(job['stop'] as String, () => []).add(job);
    }
    final again = walkGroups(_baseStops, byStop, off: off.difference(back))
        .where((g) => g.stops.contains(stop)).firstOrNull;
    if (again == null) return null;
    return (grouped: false, onPressed: () async {
      await widget.store.putBackInWalk(again.stops);
      debugPrint('REAL_FLOW stage=walk_regroup portals=${again.stops.length}');
      if (mounted) setState(() {});
    });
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
      try {
        await widget.store.recordLoadPoint(start);
        // Carga recomendada: today's stops, kept only as the result.
        await widget.store.saveLoadAdvice(LoadAdvice.analyse(zones: widget.store.zones,
            jobs: [for (final j in widget.store.jobs) if (j['status'] == 'pending') j], point: start));
      } catch (_) {/* never stops the route */}
      signal.throwIfCancelled();
      final proposal = await _engine.propose(widget.store, start, signal);
      _flowLog('route_proposed');
      await _keepRouteMessageVisible(transitionClock);
      signal.throwIfCancelled();
      if (!mounted || generation != _generation) return;
      setState(() => _optimizing = false);
      _flowLog('route_dialog');
      // RB-RUTA-042: portals on foot, in one line; «Desagrupar» stays on the card.
      // Counted on the proposed order, the one «Optimizar» applies: the
      // groups follow the route order (revisión del 05-12-2026).
      final proposed = proposal.snapshot.stopOrder;
      final walk = _walkGroupsFor([
        ...proposed.where(_baseStops.contains),
        ..._baseStops.where((s) => !proposed.contains(s)),
      ]);
      final walkPortals = walk.fold<int>(0, (n, g) => n + g.stops.length);
      if (walk.isNotEmpty) {
        _flowLog('walk_group groups=${walk.length} portals=$walkPortals '
            'numbering=${walk.where((g) => g.byNumbering).length}');
      }
      // RB-RUTA-043 (Danny, 05-12-2026). F1: what optimising saves against
      // what the rider would do otherwise. F3: packages coming back to an
      // accepted route are placed in it without moving the rest.
      final placed = proposal.placed;
      final full = proposal.snapshot.metrics;
      final baseline = proposal.baseline;
      final String? saving;
      final bool recommendFull;
      if (placed != null) {
        saving = !placed.measured ? null : placed.usual
            ? savingLine(full, placed.metrics, against: 'tu orden habitual',
                lead: 'Optimizar ahorra', none: 'Optimizar apenas ahorra tiempo')
            : savingLine(full, placed.metrics, against: 'solo colocarlos',
                lead: 'Optimizar todo ahorra', none: 'Optimizar todo apenas ahorra tiempo');
        // F4: placing does not know about windows or urgent stops; with any
        // of them, optimising everything is the recommendation.
        recommendFull = proposal.windows > 0 ||
            (placed.measured && savesEnough(full, placed.metrics));
      } else {
        saving = baseline == null ? null : savingLine(full, baseline,
            against: proposal.baselineIsCurrent ? 'tu orden actual' : 'repartir por cercanía');
        recommendFull = baseline == null || savesEnough(full, baseline);
      }
      _flowLog('route_saving known=${saving != null} placed=${placed != null} '
          'recommend=${recommendFull ? 'optimize' : placed != null ? 'place' : 'keep'}');
      final finish = placed != null && !recommendFull
          ? proposal.finishOf(placed.metrics) : proposal.estimatedFinish;
      final time = '${finish.hour.toString().padLeft(2, '0')}:${finish.minute.toString().padLeft(2, '0')}';
      Widget choice(Key key, String label, String value, bool recommended) =>
          recommended
              ? FilledButton(key: key, onPressed: () => Navigator.pop(context, value), child: Text(label))
              : TextButton(key: key, onPressed: () => Navigator.pop(context, value), child: Text(label));
      final previous = _accepted;
      final wasByLocation = widget.store.deliveryByLocation;
      final picked = await showDialog<String>(context: context,
        builder: (context) => RiderBizGradientAlertDialog(
          title: Text('Fin de la jornada estimada para hoy: $time',
            key: const Key('route-estimated-finish')),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(placed?.usual == true ? '¿Sigues tu orden habitual u optimizas?'
                  : placed != null ? '¿Colocas los paquetes en tu ruta u optimizas todo?' : '¿Deseas optimizar?'),
              if (saving != null)
                Padding(padding: const EdgeInsets.only(top: 12), child: Row(children: [
                  const Icon(Icons.timer_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(child: Text(saving, key: const Key('route-saving'),
                    style: const TextStyle(fontWeight: FontWeight.w600))),
                ])),
              if (_returning > 0)
                Padding(padding: const EdgeInsets.only(top: 12), child: Row(children: [
                  const Icon(Icons.replay, size: 18),
                  const SizedBox(width: 6),
                  Expanded(child: Text(
                    _returning == 1 ? '1 paquete vuelve a la ruta' : '$_returning paquetes vuelven a la ruta',
                    key: const Key('route-retry-count'))),
                ])),
              // No engine: the phone proposes an approximate order. The
              // uncertainty is never hidden (quality rules).
              if (walk.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 12), child: Row(children: [
                  const Icon(Icons.directions_walk, size: 18),
                  const SizedBox(width: 6),
                  Expanded(child: Text(
                    '$walkPortals portales a pie en ${walk.length} ${walk.length == 1 ? 'parada' : 'paradas'}',
                    key: const Key('route-walk-groups'))),
                ])),
              // F6: zone by zone of the van, preferred when it costs little.
              if (proposal.zoning case final z?)
                Padding(padding: const EdgeInsets.only(top: 12), child: Row(children: [
                  const Icon(Icons.view_module_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(child: Text(z.chosen
                      ? 'Por zonas de la furgoneta: ${z.zones.join(' → ')}'
                        '${z.extra.inMinutes >= 1 ? ' · +${z.extra.inMinutes} min' : ''}'
                      : 'Ir por zonas costaría ${z.extra.inMinutes} min más: se mezclan zonas',
                    key: const Key('route-zoning'))),
                ])),
              // F4: windows and urgent stops that the order cannot keep.
              if (proposal.windowsMissed > 0)
                Padding(padding: const EdgeInsets.only(top: 12), child: Row(children: [
                  Icon(Icons.schedule, size: 18, color: Theme.of(context).colorScheme.error),
                  const SizedBox(width: 6),
                  Expanded(child: Text(proposal.windowsMissed == 1
                      ? '1 parada urgente o con franja no cabe: revisa su orden'
                      : '${proposal.windowsMissed} paradas urgentes o con franja no caben: revisa su orden',
                    key: const Key('route-windows-missed'))),
                ]))
              else if (proposal.windows > 0)
                Padding(padding: const EdgeInsets.only(top: 12), child: Row(children: [
                  const Icon(Icons.schedule, size: 18),
                  const SizedBox(width: 6),
                  Expanded(child: Text(proposal.windows == 1
                      ? '1 parada urgente o con franja, dentro de su hora'
                      : '${proposal.windows} paradas urgentes o con franja, dentro de su hora',
                    key: const Key('route-windows-kept'))),
                ])),
              if (proposal.approximate)
                const Padding(padding: EdgeInsets.only(top: 12), child: Text(
                  'Orden aproximado calculado en el móvil, sin calles ni tráfico: '
                  'no hay conexión con el motor de rutas.',
                  key: Key('route-approximate'))),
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
          actions: placed?.usual == true ? [
            // F5 (ADR-004 §6.1): the rider's usual order, or optimise.
            choice(const Key('route-usual-order'), 'Mi orden habitual', 'place', !recommendFull),
            choice(const Key('route-accept-optimization'), 'Optimizar', 'all', recommendFull),
          ] : placed != null ? [
            choice(const Key('route-accept-optimization'), 'Optimizar todo', 'all', recommendFull),
            choice(const Key('route-place-returning'), 'Colocar en mi ruta', 'place', !recommendFull),
          ] : [
            choice(const Key('route-decline-optimization'), 'NO optimizar', 'no', !recommendFull),
            choice(const Key('route-accept-optimization'), 'Optimizar', 'all', recommendFull),
          ],
        ));
      signal.throwIfCancelled();
      if (!mounted || generation != _generation || picked == null) return;
      if (picked == 'no') {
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
      final accepted = picked == 'place'
          ? await placed!.accept(signal) : await proposal.accept(signal);
      _flowLog('route_accepted kind=$picked');
      await widget.store.setDeliveryMode('optimized');
      List<RouteCoordinate> path = [];
      // An approximate order has no street path: nothing is drawn rather
      // than straight lines that look like streets.
      if (!proposal.approximate) {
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
      // Danny, 05-12-2026: the first stop is said before «Empezar reparto».
      _sayNextStopNow();
      // RB-RUTA-043 F2: the change can be undone for 10 s. A banner on top,
      // so it never covers «Empezar reparto».
      _showUndo(picked == 'place' ? 'Paquetes colocados en tu ruta' : 'Ruta optimizada',
          () => unawaited(_undoRoute(previous, wasByLocation)));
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

  Timer? _undoTimer;
  ScaffoldMessengerState? _undoMessenger;
  void _hideUndo() {
    _undoTimer?.cancel();
    _undoTimer = null;
    _undoMessenger?.hideCurrentMaterialBanner();
    _undoMessenger = null;
  }

  void _showUndo(String text, VoidCallback undo) {
    final messenger = _undoMessenger = ScaffoldMessenger.of(context);
    _undoTimer?.cancel();
    messenger
      ..clearMaterialBanners()
      ..showMaterialBanner(MaterialBanner(key: const Key('route-undo-bar'),
        content: Text(text),
        leading: const Icon(Icons.check_circle_outline),
        actions: [TextButton(key: const Key('route-undo'), onPressed: () {
          _hideUndo();
          undo();
        }, child: const Text('Deshacer'))]));
    _undoTimer = Timer(const Duration(seconds: 10), _hideUndo);
  }

  /// RB-RUTA-043 F2: back to the order the rider had before accepting. With
  /// no order before, delivery goes on by location, as with «NO optimizar».
  Future<void> _undoRoute(AcceptedRouteSnapshot? previous, bool byLocation) async {
    if (!mounted || widget.store.workdayClosed) return;
    _flowLog('route_undo previous=${previous != null && !byLocation}');
    try {
      if (previous == null || byLocation) {
        await widget.store.setDeliveryMode('location');
        if (!mounted) return;
        setState(() { _byLocation = true; _path = []; _cursor = 0; });
      } else {
        await _engine.restore(widget.store, previous);
        final restored = await _engine.load(widget.store);
        if (!mounted) return;
        setState(() { _accepted = restored; _byLocation = false; _cursor = 0; });
        final from = _position;
        if (from != null) {
          try {
            final path = await _engine.geometry(_jobs, _stops, from);
            if (mounted) setState(() => _path = path);
          } catch (_) {
            if (mounted) setState(() => _path = []);
          }
        }
      }
      _sayNextStopNow();
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo deshacer. Se mantiene la ruta aceptada.');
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
      // Danny, 05-12-2026: opening RiderBiz with the route taken up again
      // says the next stop, before «Continuar reparto».
      _sayNextStopNow();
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

  /// RB-NAV-002: with Maps in front, the departure strip (8 s, then the
  /// bubble) when the van moves off. Danny, 05-12-2026: no voice on the way
  /// (it was over the navigator's): the next stop is said when RiderBiz is
  /// opened, before «Continuar reparto».
  void _announceIfDeparting(Position p) {
    if (!_route || _byLocation) return;
    if (!_overlayWanted || !_navigationStarted || _foreground) return;
    final stops = _stops;
    if (stops.isEmpty) return;
    final next = stops[_cursor.clamp(0, stops.length - 1)];
    if (!_departure.update(stop: next, lat: p.latitude, lon: p.longitude,
        speed: p.speed, at: p.timestamp)) {
      return;
    }
    if (_pendingOfGroup(next).isEmpty) return;
    unawaited(_showOverlay('strip', next));
  }

  void _startGps() {
    // The simulated workday drives the virtual van, whatever its packages
    // (fixtures or labels read in the simulation).
    if (_simulation) {
      _startSimulatedGps();
      return;
    }
    if (_jobs.every((j) => j['fixture'] == true)) return;
    _gps?.cancel();
    _gps =
        Geolocator.getPositionStream(
          locationSettings: _gpsSettings(),
        ).listen(
          (p) {
            // RB-SIM-003: RiderBiz moves the GPS itself in a navigation test.
            if (!_roadGps) _onPosition(p);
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
    // RB-SIM-003 (Danny, 05-12-2026, «la recomendada»): navigation tests with
    // the rider's own reads. Test builds only (SIM_GPS) and only with RiderBiz
    // chosen as «app de ubicación simulada»; otherwise the real GPS, as always.
    if (_roadTestBuild && _navigationStarted && _route && !_byLocation) {
      _virtualStarting = _startVirtualRoute(roadOnly: true);
    }
  }

  bool get _roadTestBuild => simulatedGpsBuild || widget.simulatedGps != null;

  void _onPosition(Position p) {
    if (!mounted) return;
    _positionAt = p.timestamp;
    _positionAccuracy = p.accuracy;
    _speed = p.speed.isFinite ? p.speed : -1;
    setState(
      () => _position = RouteCoordinate(
        latitude: p.latitude,
        longitude: p.longitude,
      ),
    );
    if (mounted) _announceIfDeparting(p);
    if (mounted) _sayArrival();
    if (mounted) _noticeArrival();
  }

  /// Danny, 05-12-2026: near the stop in course the voice says the same as
  /// when moving off, after «Has llegado.», with Maps in front or not. Once
  /// per stop (or group on foot). Danny, 05-12-2026: only with the van
  /// already stopped, after the navigator's own arrival.
  void _sayArrival({bool stopped = false}) {
    if (!_nextStopVoice || !_navigationStarted || !_route || _byLocation || !widget.store.sound) return;
    final here = stopAtLocation(_jobs, _position,
        observedAt: _positionAt, accuracy: _positionAccuracy);
    final stops = _stops;
    if (here == null || stops.isEmpty) return;
    final current = {..._walkStopsOf(stops[_cursor.clamp(0, stops.length - 1)]),
        ..._navigationStops};
    if (!current.contains(here)) return;
    final key = _walkStopsOf(here).first;
    if (_arrivalVoiced.contains(key)) return;
    if (!stopped && !_vanStopped) {
      _arrivalVoiceWait?.cancel();
      _arrivalVoiceWait = Timer(MapsOverlayContent.stoppedAfter, () {
        if (mounted) _sayArrival(stopped: true);
      });
      return;
    }
    _arrivalVoiceWait?.cancel();
    if (_pendingOfGroup(key).isEmpty || !_arrivalVoiced.add(key)) return;
    // Danny, 05-12-2026: 5 s after the navigator's «has llegado».
    unawaited(_navigatorQuiet(key).then((_) {
      final jobs = _pendingOfGroup(key);
      if (!mounted || jobs.isEmpty || !_navigationStarted) return;
      unawaited(_voice.say(nextStopAnnouncement(jobs, arrived: true)));
      debugPrint('REAL_FLOW stage=arrival_announced packages=${jobs.length}');
    }));
  }

  /// Jornada simulada (Danny, 05-12-2026): after «Empezar reparto» a virtual
  /// van drives towards the stop in course at 30 km/h and waits 10 m from it
  /// until the stop is resolved, so the voice («Próxima parada…») and the
  /// arrival notice over Maps come as in the street. Maps itself still shows
  /// the real position. Fixtures only: never a real workday, and nothing is
  /// stored as a real position.
  static const virtualSpeed = 30 / 3.6; // m/s
  static const virtualTick = Duration(seconds: 1);
  static const virtualMaxStart = 600.0; // metres

  /// GPS rate on Android after «Empezar reparto» (RB-NAV-001).
  static const navigationGpsInterval = Duration(seconds: 1);

  /// Danny, 05-12-2026: with a GPS simulator (Lockito) playing a route, Maps
  /// moves and RiderBiz follows those positions; the virtual van stops. Without
  /// one, the virtual van drives. Real positions are used only before
  /// «Empezar reparto» and never with the example packages.
  bool _mockedGps = false;

  // RB-SIM-003 (Danny, 05-12-2026): with RiderBiz chosen as «app de ubicación
  // simulada» (test builds only) the van drives along the streets and moves
  // the phone's GPS, so Maps or Waze and RiderBiz see the same van.
  late final SimulatedGps _simGps = widget.simulatedGps ?? PlatformSimulatedGps();
  bool _roadGps = false, _roadTried = false, _roadLoading = false;
  Future<void>? _virtualStarting;
  RoadPath? _road;
  String? _roadStop;
  /// Without a jump the van drives the whole way to stops up to 3 km apart.
  static const roadMaxStart = 3000.0; // metres

  void _stopRoadGps() {
    _road = null;
    _roadStop = null;
    _roadTried = false;
    if (!_roadGps) return;
    _roadGps = false;
    unawaited(_simGps.stop());
  }

  void _emitVirtual(RouteCoordinate at, double speed, double bearing) {
    _onPosition(Position(
      latitude: at.latitude,
      longitude: at.longitude,
      timestamp: DateTime.now(),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: bearing,
      headingAccuracy: 0,
      speed: speed,
      speedAccuracy: 0,
      isMocked: true,
    ));
    if (_roadGps) unawaited(_simGps.push(at, speed: speed, bearing: bearing));
  }

  /// One second of the van along the streets towards [stop].
  void _roadStep(String stop, RouteCoordinate from, RouteCoordinate to) {
    final road = _road;
    if (_roadStop == stop && road != null) {
      final step = road.advance(virtualTick.inMilliseconds / 1000);
      _emitVirtual(step.at, step.speed, step.bearing);
      return;
    }
    // A new stop: hold the position while the road comes from the Mac.
    _emitVirtual(from, 0, 0);
    if (_roadLoading) return;
    _roadLoading = true;
    unawaited(roadBetween(from, to).then((points) {
      _roadLoading = false;
      if (!mounted || !_roadGps) return;
      _road = RoadPath(points);
      _roadStop = stop;
      debugPrint('REAL_FLOW stage=sim_road points=${points.length} '
          'metres=${_road!.length.round()}');
    }));
  }

  void _startSimulatedGps() {
    final drive = _navigationStarted && _route && !_byLocation;
    debugPrint('REAL_FLOW stage=sim_gps drive=$drive byLocation=$_byLocation mocked=$_mockedGps');
    // Android: the stream also keeps the «Ruta en curso» service, so RiderBiz
    // keeps running behind Maps.
    if (Platform.isAndroid) {
      _gps?.cancel();
      _gps = Geolocator.getPositionStream(locationSettings: _gpsSettings()).listen((p) {
        // RiderBiz moves the GPS itself: its own positions come back here.
        if (_roadGps) return;
        if (p.isMocked) {
          if (!_mockedGps) debugPrint('REAL_FLOW stage=sim_gps mocked=true');
          _mockedGps = true;
          _virtualRoute?.cancel();
          _virtualRoute = null;
          _onPosition(p);
        } else if (!_mockedGps && _virtualRoute == null &&
            !_jobs.every((j) => j['fixture'] == true)) {
          _onPosition(p);
        }
      }, onError: (Object _) {});
    }
    if (drive && !_mockedGps) _virtualStarting = _startVirtualRoute();
  }

  /// [roadOnly]: in a real workday the van only drives along the streets
  /// with the simulated GPS; never the straight virtual van.
  Future<void> _startVirtualRoute({bool roadOnly = false}) async {
    if (_virtualRoute != null) return;
    // Test builds only (SIM_GPS), or a fake in the tests.
    if (_roadTestBuild && !_roadTried) {
      _roadTried = true;
      final started = await _simGps.start();
      _roadGps = started == SimulatedGpsStart.started;
      debugPrint('REAL_FLOW stage=sim_gps road=${started.name} real=$roadOnly');
      if (!mounted || _virtualRoute != null || !_navigationStarted) {
        if (!_navigationStarted) _stopRoadGps();
        return;
      }
    }
    if (roadOnly && !_roadGps) return;
    debugPrint('REAL_FLOW stage=virtual_route start=true road=$_roadGps');
    _virtualRoute = Timer.periodic(virtualTick, (_) => _virtualStep());
    // The first position at once, before Maps or Waze computes its route.
    _virtualStep();
  }

  void _virtualStep() {
    if (!mounted || !_route || !_navigationStarted || _byLocation) {
      _virtualRoute?.cancel();
      _virtualRoute = null;
      return;
    }
    final stops = _stops;
    var from = _position;
    if (stops.isEmpty || from == null) return;
    final next = stops[_cursor.clamp(0, stops.length - 1)];
    final target = _navigationTargetOf(next);
    if (target == null) return;
    final to = target.destination;
    var left = DepartureWatch.distanceMetres(
        from.latitude, from.longitude, to.latitude, to.longitude);
    final maxStart = _roadGps ? roadMaxStart : virtualMaxStart;
    // Far from the stop (the real position at home): the van starts 600 m
    // away, so each stop takes about a minute (3 km along the streets).
    if (left > maxStart && _roadStop != _walkStopsOf(next).first) {
      final f = 1 - maxStart / left;
      from = RouteCoordinate(
        latitude: from.latitude + (to.latitude - from.latitude) * f,
        longitude: from.longitude + (to.longitude - from.longitude) * f);
      left = maxStart;
    }
    if (_roadGps) {
      _roadStep(_walkStopsOf(next).first, from, to);
      return;
    }
    if (left > virtualMaxStart) {
      final f = 1 - virtualMaxStart / left;
      from = RouteCoordinate(
        latitude: from.latitude + (to.latitude - from.latitude) * f,
        longitude: from.longitude + (to.longitude - from.longitude) * f);
      left = virtualMaxStart;
    }
    final step = math.min(virtualSpeed * virtualTick.inMilliseconds / 1000,
        math.max(0.0, left - 10));
    final f = left == 0 ? 0.0 : step / left;
    _onPosition(Position(
      latitude: from.latitude + (to.latitude - from.latitude) * f,
      longitude: from.longitude + (to.longitude - from.longitude) * f,
      timestamp: DateTime.now(),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: step / (virtualTick.inMilliseconds / 1000),
      speedAccuracy: 0,
      isMocked: true,
    ));
  }

  // ---- RB-NAV-001 -------------------------------------------------------

  /// Only after «Empezar reparto»: Android keeps the position coming with a
  /// foreground service («Ruta en curso», no address); iOS with «Mientras se
  /// usa» and the location background mode, never «Siempre».
  LocationSettings _gpsSettings() {
    if (_navigationStarted && _route && Platform.isAndroid) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
        // Prueba con Lockito 05-12-2026: the default asks the GPS every 5 s,
        // up to 70 m at 50 km/h, so «Has llegado» came after Maps' own.
        // Every second while the route is on, as Maps does.
        intervalDuration: navigationGpsInterval,
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Ruta en curso',
          notificationText: 'RiderBiz te avisará al llegar a la parada.',
          notificationChannelName: 'Ruta en curso',
          notificationIcon: AndroidResource(
              name: LocalArrivalNotifications.smallIcon, defType: 'drawable'),
          setOngoing: true,
        ),
      );
    }
    if (_navigationStarted && _route && Platform.isIOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    }
    return const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 10);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Maps in front leaves RiderBiz paused (Android) or hidden.
    _foreground = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _wentAway = true;
    if (state == AppLifecycleState.resumed) {
      if (_wentAway) _announceOnReturn();
      _wentAway = false;
      final resumed = _resumed;
      _resumed = null;
      if (resumed != null && !resumed.isCompleted) resumed.complete();
    }
    // RB-NAV-002: behind Maps during the delivery, only the bubble of the
    // stop in course (Android hides it when RiderBiz comes back).
    if (state == AppLifecycleState.paused && _overlayWanted && _navigationStarted &&
        _route && !_byLocation) {
      final stops = _stops;
      if (stops.isNotEmpty) {
        unawaited(_showOverlay('bubble', stops[_cursor.clamp(0, stops.length - 1)]));
      }
    }
  }

  // ---- RB-NAV-002 -------------------------------------------------------

  /// Maps overlay switched on by the rider (the system permission is checked
  /// each time a card is shown).
  bool get _overlayWanted => _overlay.supported && widget.store.mapsOverlay == 'on';

  bool get _dark => mounted && Theme.of(context).brightness == Brightness.dark;

  /// Strip or bubble of [stop] (and its group on foot). Metadata only in the log.
  Future<MapsOverlayResult> _showOverlay(String kind, String stop) async {
    final key = _walkStopsOf(stop).first;
    final content = MapsOverlayContent.of(key, _pendingOfGroup(key));
    if (content == null) return MapsOverlayResult.unavailable;
    _overlayStop = key;
    final result = kind == 'strip'
        ? await _overlay.showDeparture(content, dark: _dark)
        : await _overlay.showBubble(content, dark: _dark);
    debugPrint('REAL_FLOW stage=overlay_$kind result=${result.name} packages=${content.packages}');
    return result;
  }

  /// Tapping the card, the bubble or «Abrir parada»: RiderBiz in front with
  /// the stop open.
  void _openOverlay() {
    final stop = _overlayStop;
    if (stop == null || !mounted) return;
    debugPrint('REAL_FLOW stage=overlay_open');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _route) _stopDetails(stop);
    });
  }

  /// Asked once, at the first «Empezar reparto» (Android only). «Activar»
  /// opens the system setting and the delivery goes on when the rider comes
  /// back; «Ahora no» keeps the notification and never asks again.
  Future<void> _askOverlayOnce() async {
    if (!_overlay.supported || widget.store.mapsOverlay != 'ask' || !mounted) return;
    if (await _overlay.canDraw()) {
      await widget.store.savePreferences(overlay: 'on');
      return;
    }
    if (!mounted) return;
    final activate = await showModalBottomSheet<bool>(context: context,
        builder: (context) => const MapsOverlayPermissionSheet());
    if (!mounted) return;
    await widget.store.savePreferences(overlay: activate == true ? 'on' : 'off');
    debugPrint('REAL_FLOW stage=overlay_permission choice=${activate == true ? 'on' : 'off'}');
    if (activate != true) return;
    final back = _resumed = Completer<void>();
    await _overlay.openSettings();
    await back.future.timeout(const Duration(minutes: 2), onTimeout: () {});
  }

  /// Pending packages of [stop] and of its group on foot.
  List<Map<String, dynamic>> _pendingOfGroup(String stop) => [
    for (final id in _walkStopsOf(stop))
      ..._jobs.where((j) => j['stop'] == id && j['status'] == 'pending'),
  ];

  StopNavigationTarget? _navigationTargetOf(String stop) =>
      navigationTargetFor(_pendingOfGroup(stop),
          parkAtPortal: _walkGroups.where((g) => g.stops.contains(stop)).firstOrNull?.anchor);

  /// One tap, no dialogs: Google Maps, or Waze when Maps is not installed.
  /// Only coordinates leave RiderBiz, never the address.
  Future<void> _navigate(String stop) async {
    if (_navigating) return;
    final target = _navigationTargetOf(stop);
    if (target == null) return;
    _navigating = true;
    try {
      final first = !_navigationStarted;
      _navigationStops = _walkStopsOf(stop).toSet();
      if (first) {
        await _askOverlayOnce();
        if (!mounted) return;
        setState(() => _navigationStarted = true);
        // The simulated workday gives the same notices over Maps.
        try {
          // The permission prompt (Android 13+, iOS) comes once, before Maps.
          await _notices.prepare(_openArrival);
        } catch (_) {}
        if (!mounted) return;
        if (_route) _startGps();
        // RB-SIM-003: the simulated GPS is in place before the navigator
        // computes its route (no jump nor «Redirigiendo»).
        await _virtualStarting?.timeout(const Duration(seconds: 2), onTimeout: () {});
        if (!mounted) return;
      }
      final opened = await _navigator.navigateWithFallback(
        // RB-NAV-003: the navigator chosen in Ajustes › Reparto, then the other.
        apps: widget.store.navigator == 'waze'
            ? const [NavigationApp.waze, NavigationApp.googleMaps]
            : const [NavigationApp.googleMaps, NavigationApp.waze],
        destination: target.destination,
      );
      // Metadata only: never the address or the coordinates.
      debugPrint('REAL_FLOW stage=navigate app=${opened.app.storageKey} '
          'result=${opened.outcome.name} approximate=${target.approximate} first=$first');
      if (opened.outcome == NavigationLaunchOutcome.failed && mounted) {
        setState(() => _error = 'No se pudo abrir Google Maps ni Waze.');
      }
    } catch (_) {
      debugPrint('REAL_FLOW stage=navigate result=error');
      if (mounted) setState(() => _error = 'No se pudo abrir Google Maps ni Waze.');
    } finally {
      _navigating = false;
    }
  }

  /// With RiderBiz behind Maps: one notice when the van reaches the stop in
  /// course (or the one Maps was opened for), by the same 50 m rule as the
  /// delivery by location. Never repeated for the same stop.
  void _noticeArrival({bool stopped = false}) {
    if (_foreground || !_navigationStarted || !_route || _byLocation) {
      _arrivalWait?.cancel();
      return;
    }
    final here = stopAtLocation(_jobs, _position,
        observedAt: _positionAt, accuracy: _positionAccuracy);
    final stops = _stops;
    if (here == null || stops.isEmpty) {
      _arrivalWait?.cancel();
      return;
    }
    final current = {..._walkStopsOf(stops[_cursor.clamp(0, stops.length - 1)]),
        ..._navigationStops};
    if (!current.contains(here)) return;
    final key = _walkStopsOf(here).first;
    final card = _overlayWanted;
    // Danny, 05-12-2026: the card (or the notification) waits until the van
    // is stopped.
    if (!stopped && !_vanStopped) {
      _arrivalWait?.cancel();
      _arrivalWait = Timer(MapsOverlayContent.stoppedAfter, () {
        if (mounted) _noticeArrival(stopped: true);
      });
      return;
    }
    _arrivalWait?.cancel();
    if (ArrivalNotice.of(key, _pendingOfGroup(key)) == null || !_arrivals.claim(key)) return;
    // Danny, 05-12-2026: 5 s after the navigator's «has llegado».
    unawaited(_navigatorQuiet(key).then((_) {
      if (!mounted || _foreground || !_navigationStarted) return;
      final notice = ArrivalNotice.of(key, _pendingOfGroup(key));
      if (notice == null) return;
      final content = card ? MapsOverlayContent.of(key, _pendingOfGroup(key)) : null;
      if (content != null) {
        unawaited(_showArrivalCard(notice, content));
        return;
      }
      _showArrivalNotification(notice);
    }));
  }

  late final NavigatorAudio _navAudio = widget.navigatorAudio ?? PlatformNavigatorAudio();

  /// One wait per stop, shared by the voice and the card.
  final _quiet = <String, Future<void>>{};

  Future<void> _navigatorQuiet(String key) => _quiet[key] ??= () async {
    var stopped = Duration.zero;
    while (mounted) {
      final wait = NavigatorQuiet.wait(await _navAudio.state(), stopped);
      if (wait == Duration.zero) return;
      await Future<void>.delayed(wait);
      stopped += wait;
    }
  }();

  void _showArrivalNotification(ArrivalNotice notice) {
    _arrivals.shown(notice);
    unawaited(_notices.show(notice).catchError((Object _) {}));
    debugPrint('REAL_FLOW stage=arrival_notice packages=${_pendingOfGroup(notice.stop).length}');
  }

  /// The arrival card over Maps; the notification when it cannot be shown
  /// (no permission, locked screen).
  Future<void> _showArrivalCard(ArrivalNotice notice, MapsOverlayContent content) async {
    _overlayStop = content.stop;
    final result = await _overlay.showArrival(content, dark: _dark);
    debugPrint('REAL_FLOW stage=arrival_card result=${result.name} packages=${content.packages}');
    if (result.notShown && mounted) _showArrivalNotification(notice);
  }

  /// Tapping the notice brings RiderBiz to the front with the stop open.
  void _openArrival(int id) {
    final stop = _arrivals.stopOf(id);
    if (stop == null || !mounted) return;
    debugPrint('REAL_FLOW stage=arrival_open');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _route) _stopDetails(stop);
    });
  }

  void _stopResolved(Set<String> stops, Set<String> current) {
    for (final id in _arrivals.takeShownFor(stops)) {
      unawaited(_notices.dismiss(id).catchError((Object _) {}));
    }
    if (_overlayStop != null && stops.contains(_overlayStop)) {
      _overlayStop = null;
      unawaited(_overlay.hide());
    }
    if (!mounted) return;
    setState(() => _cursor = 0);
    _scheduleAutoNavigate(current);
  }

  /// Danny, 05-12-2026: after the last package of the stop in course the
  /// rider confirms in the operator's app and in RiderBiz, leaves RiderBiz
  /// (or turns the screen off) and walks to the van. When RiderBiz comes
  /// back, the voice says the next stop; the navigator opens only with
  /// «Continuar reparto». Not with packages left there, nor after a retry,
  /// nor without stops left.
  void _scheduleAutoNavigate(Set<String> resolved) {
    if (resolved.isEmpty || !_navigationStarted || !_route || _byLocation || _closing) return;
    if (_jobs.any((j) => resolved.contains(j['stop']) && j['status'] == 'pending')) return;
    if (_stops.isEmpty) return;
    _nextOnReturn = true;
  }

  /// The stop already said by voice («En la próxima parada…»).
  String? _announced;

  /// The next stop is said when RiderBiz comes back to the front.
  bool _nextOnReturn = false, _wentAway = false;

  void _sayNextStopNow() {
    _nextOnReturn = true;
    _announceOnReturn();
  }

  void _announceOnReturn() {
    if (!_nextOnReturn || !_route || _byLocation || _packageSheetOpen) return;
    _nextOnReturn = false;
    if (!_nextStopVoice || !widget.store.sound) return;
    final stops = _stops;
    if (stops.isEmpty) return;
    final next = stops[_cursor.clamp(0, stops.length - 1)];
    if (_announced == next) return;
    final jobs = _pendingOfGroup(next);
    if (jobs.isEmpty) return;
    _announced = next;
    unawaited(_voice.say(nextStopAnnouncement(jobs)));
    debugPrint('REAL_FLOW stage=next_stop_announced on=return packages=${jobs.length}');
  }

  void _cancelAutoNavigate({bool log = true}) {
    if (_autoNavigateLabel == null && _autoNavigateTimer == null) return;
    final pending = _autoNavigateLabel != null;
    _autoNavigateTimer?.cancel();
    _autoNavigateTimer = null;
    if (pending && log) debugPrint('REAL_FLOW stage=auto_navigate result=cancelled');
    if (mounted && pending) setState(() => _autoNavigateLabel = null);
  }

  /// Back to preparation or the workday closed: no foreground GPS, no
  /// notices left on screen, «Empezar reparto» again next time.
  void _endNavigation() {
    _cancelAutoNavigate(log: false);
    for (final id in _arrivals.takeAllShown()) {
      unawaited(_notices.dismiss(id).catchError((Object _) {}));
    }
    _arrivals.reset();
    _arrivalVoiced.clear();
    _arrivalWait?.cancel();
    _arrivalVoiceWait?.cancel();
    _announced = null;
    _nextOnReturn = false;
    _quiet.clear();
    _overlayStop = null;
    unawaited(_overlay.hide());
    _mockedGps = false;
    _virtualRoute?.cancel();
    _virtualRoute = null;
    _stopRoadGps();
    _navigationStarted = false;
    _navigationStops = {};
  }

  Widget _autoNavigateStrip(String label) => Positioned(
    top: 28, left: 12, right: 12,
    child: Semantics(liveRegion: true, child: Material(
      key: const Key('auto-navigate-strip'),
      color: Theme.of(context).colorScheme.surface,
      elevation: 3,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.only(left: 16),
        child: Row(children: [
          const Icon(Icons.navigation_outlined, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
          TextButton(key: const Key('auto-navigate-cancel'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _cancelAutoNavigate, child: const Text('Cancelar')),
        ]),
      ),
    )),
  );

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
  Future<Map<String, dynamic>> _billingFor(Map<String, dynamic> job, String outcome) async {
    final complete = ['delivered', 'collected'].contains(outcome);
    if (!complete || (job['fixture'] == true && !widget.store.isSimulation)) return const {};
    final operators = await (_database.select(_database.logisticsOperators)
          ..where((row) => row.isActive.equals(true))).get();
    final carrier = operators.where((operator) => operator.id == job['carrierId']).firstOrNull;
    OperatorTariff? tariff;
    if (carrier != null) {
      tariff = (await OperatorTariffService(_database)
          .activeTariffsForOperator(operatorId: carrier.id)).firstOrNull;
    }
    return {
      'carrierId': carrier?.id,
      'carrierName': carrier?.name,
      'tariffId': tariff?.id,
      'tariffVersionSnapshot': tariff?.version,
      'unitPriceMinorSnapshot': outcome == 'collected'
          ? tariff?.pickupUnitPriceMinor : tariff?.unitPriceMinor,
      'currencySnapshot': tariff?.currency,
      'vatIncludedSnapshot': tariff?.pricesIncludeVat ?? false,
    };
  }

  /// RB-RUTA-040 P3: every pending delivery of one portal confirmed with one
  /// button and one confirmation. Only packages of the same stop, never of
  /// the whole street; each one keeps its operator for the accounts.
  Future<bool> _deliverStop(List<Map<String, dynamic>> group) async {
    if (_handlingParcel || _closing || group.isEmpty) return false;
    final byOperator = <String, int>{};
    for (final job in group) {
      final name = shownOperator('${job['visibleBrand'] ?? job['carrierName'] ?? 'Operador sin identificar'}');
      byOperator.update(name, (n) => n + 1, ifAbsent: () => 1);
    }
    setState(() => _handlingParcel = true);
    try {
      final saved = await showDialog<bool>(context: context,
        builder: (_) => ParcelConfirmationDialog(
          title: '¿Confirmar ${group.length} entregas?',
          message: '${_whereLine(group)}\n'
              '${byOperator.entries.map((e) => '${e.value} ${e.key}').join(' · ')}\n'
              'Se guarda una entrega por paquete.',
          successLabel: '${group.length} entregas confirmadas',
          onConfirm: () async {
            final results = [
              for (final job in group)
                (id: job['id'] as Object, outcome: 'delivered',
                    billing: await _billingFor(job, 'delivered')),
            ];
            await widget.store.recordWorkResults(results);
            if (mounted) setState(() => _error = null);
          },
        ));
      return saved == true;
    } finally {
      if (mounted) setState(() => _handlingParcel = false);
    }
  }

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
          'vatIncludedSnapshot': tariff?.pricesIncludeVat ?? false,
        },
      },
    );
    if (mounted) setState(() => _error = null);
  }

  /// RB-PUNTO-001: one tap on the card of a package left for later. The
  /// result is saved at once and the card leaves the list.
  Future<void> _pendingResult(Map<String, dynamic> job, String outcome) async {
    if (_handlingParcel || _closing) return;
    setState(() => _handlingParcel = true);
    try {
      await _applyPendingResult(job, outcome);
      if (mounted) setState(() => _error = null);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo guardar el resultado. Reintenta.');
    } finally {
      if (mounted) setState(() => _handlingParcel = false);
    }
  }

  /// Saves one result of the approved pending card (pending list and the
  /// one-by-one review at the close) and confirms it in a short message.
  Future<void> _applyPendingResult(Map<String, dynamic> job, String outcome) async {
    final id = job['id'] as Object;
    final messenger = ScaffoldMessenger.of(context);
    final network = pickupNetworkFor('${job['carrierName'] ?? job['visibleBrand'] ?? ''}');
    if (outcome == 'returned') {
      await widget.store.returnWorkJobToOperator(id);
    } else if (outcome == deliveredAtPoint) {
      if (network == null) return;
      // Danny, 05-12-2026: paid with the operator's delivery tariff.
      final billing = await _billingFor(job, 'delivered');
      await widget.store.recordWorkResult(id, deliveredAtPoint,
        allowRetryOutcome: true,
        billing: {
          ...billing,
          'carrierId': billing['carrierId'] ?? job['carrierId'],
          'carrierName': billing['carrierName'] ?? job['carrierName'],
          'pickupNetwork': network.id,
        });
    } else {
      await _saveParcelOutcome(id, outcome);
    }
    messenger.removeCurrentSnackBar();
    messenger.showSnackBar(SnackBar(duration: const Duration(milliseconds: 1400),
      content: Text(switch (outcome) {
        'returned' => job['kind'] == 'pickup' ? 'Recogida devuelta al operador' : 'Devuelto al operador',
        'collected' => 'Recogida confirmada',
        'delivered' => 'Entrega confirmada',
        _ => 'Entregado en ${network?.name ?? 'punto de recogida'}',
      })));
  }

  /// The approved pending card (RB-PUNTO-001) with its one-tap results.
  /// [onResult] receives 'retry', 'delivered'/'collected', deliveredAtPoint
  /// or 'returned'.
  Widget _pendingCard(Map<String, dynamic> job, void Function(String) onResult,
      {bool retryMarked = false}) =>
      ParcelIdentityCard(job: job, retryMarked: retryMarked,
        onRetry: ['absent', 'not_collected'].contains(job['status'])
            ? () => onResult('retry') : null,
        onDelivered: () => onResult(job['kind'] == 'pickup' ? 'collected' : 'delivered'),
        network: widget.store.enabledPickupNetwork(
            '${job['carrierName'] ?? job['visibleBrand'] ?? ''}'),
        onNetwork: () => onResult(deliveredAtPoint),
        onNotDelivered: () => onResult('returned'));

  /// RB-PUNTO-001: «Reintentar» puts the packages back in the route and asks
  /// again whether to optimise (never applied by itself). Danny, 05-12-2026:
  /// once for all the packages marked in the list.
  Future<void> _retryInRoute(List<Map<String, dynamic>> jobs) async {
    if (_handlingParcel || _closing || _optimizing) return;
    try {
      for (final job in jobs) {
        await widget.store.retryWorkJob(job['id'] as Object);
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo volver a incluir el paquete. Reintenta.');
      return;
    }
    if (!mounted) return;
    debugPrint('REAL_FLOW stage=retry_in_route packages=${jobs.length}');
    _returning = jobs.length;
    try {
      if (_unlocatedStops.isEmpty) await _prepareRoute();
    } finally {
      _returning = 0;
    }
  }

  /// Packages coming back from «Intentar más tarde», shown in the question.
  int _returning = 0;

  Future<bool> _result(Object id, String outcome, {
    required GlobalKey source, required GlobalKey target, List<Object>? group,
  }) async {
    // Danny, 05-12-2026: a floor card resolves its packages together; each
    // one is still saved on its own.
    final all = group ?? [id];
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
          title: all.length > 1
              ? (complete ? '¿Confirmar ${all.length} entregas?' : '¿${all.length} entregas no efectuadas?')
              : complete
              ? (pickup ? '¿Confirmar recogida?' : '¿Confirmar entrega?')
              : (pickup ? '¿Recogida no efectuada?' : '¿Entrega no efectuada?'),
          message: '${parcelTitle(_jobs.firstWhere((j) => j['id'] == id, orElse: () => <String, dynamic>{}))}'
              '${all.length > 1 ? ' · ${all.length} paquetes' : ''}'
              '${complete ? '' : '\nPasará${all.length > 1 ? 'n' : ''} a Intentar más tarde.'}',
          successLabel: complete ? (pickup ? 'Recogida confirmada' : 'Entrega confirmada') : null,
          onConfirm: () async {
            for (final each in all) {
              await _saveParcelOutcome(each, outcome);
            }
          },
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

  /// RB-RUTA-040 P4 (approved by Danny): the day closes from one window.
  /// Tap 1 opens it, tap 2 closes: pending services go back to their
  /// operator by default (never marked as delivered). «Revisar uno a uno»
  /// keeps the previous review for whoever wants it.
  Future<void> _closeWorkday() async {
    if (_closing || _handlingParcel || !_canReviewClosure) return;
    setState(() => _closing = true);
    try {
      final pending = _jobs.where(unresolvedJob).toList();
      final choice = await showDialog<String>(context: context,
        builder: (context) => WorkdayClosureDialog(jobs: _jobs, pending: pending));
      if (choice == null || !mounted) return;
      if (choice == 'close') {
        if (pending.isNotEmpty) {
          await widget.store.returnWorkJobsToOperator(
              pending.map((job) => job['id'] as Object));
        }
        await widget.store.closeWorkday();
        await _gps?.cancel();
        _endNavigation();
        if (mounted) setState(() { _route = false; _reading = false; _error = null; });
        return;
      }
      while (mounted) {
        final job = _jobs.where(unresolvedJob).firstOrNull;
        if (job == null) break;
        // RB-PUNTO-001: the same approved pending card, one tap per result.
        if (!mounted) break;
        final outcome = await showDialog<String>(context: context,
          builder: (dialog) => RiderBizGradientAlertDialog(
            // Wider than a default dialog: the card keeps its buttons on one line.
            insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
            contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            title: const Text('Revisar pendiente al cierre'),
            content: SingleChildScrollView(child: _pendingCard(Map<String, dynamic>.from(job),
                (outcome) => Navigator.pop(dialog, outcome))),
            actions: [
              TextButton(key: const Key('closure-review-back'),
                  onPressed: () => Navigator.pop(dialog), child: const Text('Volver')),
            ],
          ));
        if (outcome == null || !mounted) return;
        if (outcome == 'retry') {
          // Back into the route: the day stays open.
          _closing = false;
          await _retryInRoute([job]);
          return;
        }
        await _applyPendingResult(job, outcome);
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
      _endNavigation();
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
    // Danny, 05-12-2026: from the portal where the van stopped outwards, and
    // a group on foot keeps its colour until each package is resolved.
    final walkAtOpen = retryOnly ? const <WalkGroup>[]
        : _walkGroups.where((g) => g.stops.any(ids.contains)).toList();
    final groupedAtOpen = {for (final g in walkAtOpen) ...g.stops};
    final van = _position;
    final ordered = [...nearestFirst(visible,
        van: van == null ? null : (lat: van.latitude, lon: van.longitude),
        anchor: walkAtOpen.firstOrNull?.anchor)];
    visible..clear()..addAll(ordered);
    _packageSheetOpen = true;
    _cancelAutoNavigate(log: false);
    // RB-NAV-001: resolving the stop the rider is navigating to opens the
    // next one; a retry from the pending list never does.
    final routeStops = _stops;
    final currentGroup = retryOnly || routeStops.isEmpty ? <String>{}
        : _walkStopsOf(routeStops[_cursor.clamp(0, routeStops.length - 1)]).toSet();
    final resolvesCurrent = ids.any(currentGroup.contains);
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
              // Danny, 05-12-2026: one touch for every delivery of the
              // stop, all floors and portals; each package is saved apart.
              if (_deliveriesOf(retryOnly ? const [] : visible) case final all when all.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FilledButton.icon(
                    key: const Key('deliver-stop-all'),
                    onPressed: _handlingParcel ? null : () async {
                      update(() => notice = null);
                      final saved = await _deliverStop(all);
                      if (!saved || !context.mounted) return;
                      final done = all.map((j) => j['id']).toSet();
                      visible.removeWhere((entry) => done.contains(entry['id']));
                      if (visible.isNotEmpty) { update(() {}); return; }
                      Navigator.pop(context);
                      _stopResolved(ids, resolvesCurrent ? currentGroup : const {});
                    },
                    icon: const Icon(Icons.done_all),
                    label: Text('Confirmar todas las entregas (${all.length})', textAlign: TextAlign.center),
                  ),
                ),
              // Danny, 05-12-2026: the packages of one floor in one card.
              for (final (job, floor) in _floorCards(visible, all: !retryOnly))
                ParcelActionCard(
                  key: ValueKey('parcel-actions-${job['id']}'),
                  job: job,
                  floor: floor,
                  showOperator: true, // always (Danny, 03/12/2026)
                  walkToggle: retryOnly ? null : _walkToggleOf(job['stop'] as String),
                  walk: groupedAtOpen.contains(job['stop']) &&
                      !widget.store.walkOff.contains(job['stop']),
                  observations: _observationsFor(job),
                  onResult: (outcome, source) async {
                    update(() => notice = null);
                    final saved = floor != null && outcome == 'delivered'
                        ? await _deliverStop(floor)
                        : await _result(job['id'] as Object, outcome,
                            source: source, target: pendingAnchor,
                            group: floor?.map((j) => j['id'] as Object).toList());
                    if (saved && context.mounted && ['absent', 'not_collected'].contains(outcome)) {
                      update(() => notice = 'Guardado en pendientes');
                    }
                    return saved;
                  },
                  onHandled: () {
                    if (!context.mounted) return;
                    final done = {for (final j in floor ?? [job]) j['id']};
                    visible.removeWhere((entry) => done.contains(entry['id']));
                    if (visible.isNotEmpty) { update(() {}); return; }
                    Navigator.pop(context);
                    _stopResolved(ids, resolvesCurrent ? currentGroup : const {});
                  },
                ),
            ],
          ),
        ),
      ),
    ).whenComplete(() { _packageSheetOpen = false; });
  }

  /// «Portal 3 · 1º B» for one floor; «2 en portal 2 · 3 en portal 3» for
  /// several portals; «2 en 1º A · 1 en 3º B» for several floors of one.
  static String _whereLine(List<Map<String, dynamic>> group) {
    final places = <String, int>{};
    final portals = {for (final j in group) addressPattern('${j['address'] ?? ''}').portal};
    if (portals.length <= 1) {
      final floors = {for (final j in group) addressPattern('${j['address'] ?? ''}').floor.toUpperCase()};
      if (floors.length <= 1) return parcelTitle(group.first, withOperator: false);
      for (final j in group) {
        places.update(addressPattern('${j['address'] ?? ''}').floor, (n) => n + 1, ifAbsent: () => 1);
      }
      return '${portals.isEmpty || portals.single.isEmpty ? '' : 'Portal ${portals.single} · '}'
          '${places.entries.map((e) => '${e.value} en ${e.key.isEmpty ? 'sin piso' : e.key}').join(' · ')}';
    }
    for (final j in group) {
      places.update(addressPattern('${j['address'] ?? ''}').portal, (n) => n + 1, ifAbsent: () => 1);
    }
    return places.entries.map((e) => '${e.value} en ${e.key.isEmpty ? 'sin portal' : 'portal ${e.key}'}').join(' · ');
  }

  /// Pending deliveries of the window (pickups are resolved one by one).
  static List<Map<String, dynamic>> _deliveriesOf(List<Map<String, dynamic>> visible) => [
    for (final job in visible)
      if (job['kind'] != 'pickup' && job['status'] == 'pending') job,
  ];

  /// Each card of the window: one package, or every package of one floor
  /// (where the first of them is). Danny, 05-12-2026: they all go to the
  /// same door, so they are never split. Not for retries ([all] false).
  static List<(Map<String, dynamic>, List<Map<String, dynamic>>?)> _floorCards(
      List<Map<String, dynamic>> visible, {required bool all}) {
    final floorOf = <Object, List<Map<String, dynamic>>>{};
    if (all) {
      for (final floor in deliverableStopGroups(visible)) {
        for (final job in floor) {
          floorOf[job['id'] as Object] = floor;
        }
      }
    }
    return [
      for (final job in visible)
        if (floorOf[job['id']] case final floor?)
          if (floor.first['id'] == job['id']) (job, floor) else ...[]
        else
          (job, null),
    ];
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
    final nextStops = next == null ? const <String>[] : _walkStopsOf(next);
    final nextJobs = next == null
        ? <Map<String, dynamic>>[]
        : [for (final stop in nextStops)
            ..._jobs.where((j) => j['stop'] == stop && j['status'] == 'pending')];
    final pendingByStop = <String, List<Map<String, dynamic>>>{};
    for (final job in _jobs.where(unresolvedJob)) {
      pendingByStop.putIfAbsent(job['stop'] as String, () => []).add(job);
    }
    final walkStops = {for (final g in _walkGroups) ...g.stops};
    final target = next == null ? null : _navigationTargetOf(next);
    final navigation = target == null ? null : NextStopNavigation(
      // A route taken up again (some package already resolved) continues.
      label: _navigationStarted || _jobs.any((j) => j['status'] != 'pending')
          ? 'Continuar reparto' : 'Empezar reparto',
      approximate: target.approximate,
      onPressed: () {
        _cancelAutoNavigate();
        // Danny, 05-12-2026: never over the navigator's voice.
        _nextOnReturn = false;
        unawaited(_voice.stop());
        unawaited(_navigate(next!));
      },
    );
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
                        child: walkStops.contains(id)
                            // A group on foot: its own colour and a walker
                            // (Danny, 05-12-2026).
                            ? IconButton(
                                key: ValueKey('reparto-walk-marker-$id'),
                                tooltip: 'Parada agrupada a pie',
                                onPressed: () => _stopDetails(id),
                                icon: const Stack(alignment: Alignment(0, -.45), children: [
                                  Icon(Icons.location_on, color: RiderBizPalette.walkLight),
                                  Icon(Icons.directions_walk, size: 11, color: Colors.white),
                                ]),
                              )
                            : IconButton(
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
          bottom: NextStopSheet.minimumHeightFor(context, box.maxWidth, nextJobs,
                      withNavigation: navigation != null)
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
            onUngroup: nextStops.length > 1 ? () => _ungroup(next!) : null,
            navigation: navigation,
            children: [
              for (final group in pendingStreetGroups(<String>{...stops, ...pendingByStop.keys}, pendingByStop))
                _pendingStopEntry(group.ids.first, group.jobs, stopIds: group.ids),
            ],
          ),
        if (_autoNavigateLabel case final label?) _autoNavigateStrip(label),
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
              showOperator: true, // always (Danny, 03/12/2026)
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
    // Danny, 05-12-2026: «Reintentar» only marks; on closing the list they
    // all go back to the route with one question to optimise.
    final marked = <Object>{};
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
                // RB-PUNTO-001: «Reintentar» takes it back into the route
                // optimiser; each result button confirms only its own result.
                child: _pendingCard(job, (outcome) {
                  if (outcome != 'retry') {
                    marked.remove(job['id']);
                    _pendingResult(job, outcome);
                    return;
                  }
                  final id = job['id'] as Object;
                  if (!marked.remove(id)) marked.add(id);
                  (context as Element).markNeedsBuild();
                }, retryMarked: marked.contains(job['id']))),
            workNote('Solo los servicios completados generan ingresos.'),
          ],
        ),
      ),
    ).whenComplete(() {
      _packageSheetOpen = false;
      final back = [for (final job in _retryPackages) if (marked.contains(job['id'])) job];
      if (back.isNotEmpty && mounted) unawaited(_retryInRoute(back));
    });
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

  /// Closing the workday opens «Cuentas» on that day with the whole report
  /// (Danny, 05-12-2026): no separate report screen.
  Widget _closedAccounts(Map<String, dynamic> closure, {Widget? notice}) {
    final employee = widget.store.setup['role'] == 'employee';
    void history({DateTime? month}) => Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (_) => WorkdayHistoryScreen(employee: employee, closures: [
        for (final c in widget.store.workdayClosures)
          if (month == null || _inMonth(c, month)) c,
      ])));
    return AccountsScreen(
      key: ValueKey('closed-accounts-${closure['id']}'),
      store: widget.store, employee: employee,
      initialPeriod: AccountsPeriod.day,
      initialDate: DateTime.parse(closure['closedAt'] as String).toLocal(),
      closedNow: closure, closeNotice: notice,
      onAddExpense: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
        builder: (_) => ExpenseEditor(store: widget.store))),
      onHistory: history, onReports: (date) => history(month: date),
      onFixUnpriced: (accountsContext) async {
        await fixUnpricedFromReport(accountsContext, widget.store, _database, closure['id'] as String,
            replaceReport: false);
        if (mounted) setState(() {});
      },
    );
  }

  static bool _inMonth(Map<String, dynamic> closure, DateTime month) {
    final at = DateTime.parse(closure['closedAt'] as String).toLocal();
    return at.year == month.year && at.month == month.month;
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
        loadAdviceNotice(context, widget.store, () { if (mounted) setState(() {}); }),
        const SizedBox(height: 20),
        OutlinedButton.icon(key: const Key('open-closed-accounts'),
          onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
            builder: (_) => _closedAccounts(closure))),
          icon: const Icon(Icons.fact_check_outlined), label: const Text('Ver informe en Cuentas')),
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
      return _closedAccounts(closure,
        notice: loadAdviceNotice(context, widget.store, () { if (mounted) setState(() {}); }));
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
