import 'parcel_observations.dart';
import '../../data/local/data_vault.dart';
import '../route_optimization/load_advice.dart';
import '../route_optimization/usual_order.dart';
import '../route_optimization/route_optimization_models.dart' show RouteCoordinate;
import 'stop_code.dart';
import '../postal/street_rule_e.dart' show canonicalStopStreet;
import 'work_expense.dart';
import 'vat_estimate.dart';
import 'workday_summary.dart';
import '../operator_identification/pickup_networks.dart';
export 'work_expense.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const moduleLabels = {
  'quick': 'Accesos rápidos',
  'accounts': 'Contabilidad',
  'reports': 'Informes fiscales',
  'team': 'Rendimiento del equipo',
};
const shortcutLabels = {
  'scanner': 'Lectura de paquetes',
  'deliveries': 'Mi reparto',
  'expense': 'Añadir gasto',
  'vehicle': 'Furgoneta',
  'profile': 'Personalizar perfil',
  'admin': 'Administrar cuenta',
  'accounts': 'Contabilidad',
  'reports': 'Informe fiscal',
  'team': 'Mi equipo',
  'alerts': 'Avisos',
  'zones': 'Zona de reparto',
};

/// Device-local settings/expenses. Production identity/tenant sync is separate.
class WorkspaceStore extends ChangeNotifier {
  WorkspaceStore({
    SharedPreferencesAsync? preferences,
    this.memoryOnly = false,
    this.isSimulation = false,
    this.readData,
    this.writeData,
  }) : _preferences =
           preferences ??
           (memoryOnly || readData != null ? null : SharedPreferencesAsync());
  final SharedPreferencesAsync? _preferences;
  final bool memoryOnly;
  final bool isSimulation;
  final Future<String?> Function()? readData;
  final Future<void> Function(String)? writeData;
  static const storageKey = 'riderbiz.workspace.local.v1';
  static const simulationStorageKey = 'riderbiz.workspace.simulation.v1';
  String get persistenceKey => isSimulation ? simulationStorageKey : storageKey;
  String name = '';
  String? photoPath;
  String appearance = 'system';
  bool largeText = false,
      reduceMotion = false,
      autoLight = true,
      sound = true,
      haptic = true;
  bool shiftStarted = false;
  /// RB-NAV-002 (Danny, 05-12-2026): avisos encima de Maps. 'ask' hasta el
  /// primer «Empezar reparto»; 'on' tras «Activar»; 'off' con «Ahora no» o
  /// desde Ajustes. El permiso del sistema se comprueba siempre al usarlo.
  String mapsOverlay = 'ask';
  /// RB-NAV-003 (Danny, 05-12-2026): navegador de «Empezar reparto»,
  /// 'google_maps' o 'waze'; si no está instalado, se abre el otro.
  String navigator = 'google_maps';
  static const _previousDefaultModules = ['quick', 'accounts', 'reports'];
  List<String> modules = [..._previousDefaultModules, 'team'];
  static const _previousDefaultShortcuts = [
    'scanner', 'deliveries', 'expense', 'vehicle',
  ];
  static const defaultShortcuts = ['vehicle', 'profile', 'admin', 'expense'];
  List<String> shortcuts = List.of(defaultShortcuts);
  List<WorkExpense> expenses = [];
  Map<String, dynamic> setup = {};
  List<Map<String, dynamic>> zones = [];
  List<Map<String, dynamic>> jobs = [];
  List<Map<String, dynamic>> workloadHistory = [];
  List<Map<String, dynamic>> suggestions = [];
  Future<void> _writing = Future.value();

  // Scoped to the capture screen. Stored jobs retain their own operation type.
  Object? _pickupCapture;
  Object beginPickupCapture() => _pickupCapture = Object();
  /// True while reading pickups: the observations ask for a time limit.
  bool get readingPickups => _pickupCapture != null;
  void endPickupCapture(Object token) {
    if (identical(_pickupCapture, token)) _pickupCapture = null;
  }

  List<Map<String, dynamic>> _copyCapturedJobs(
    List<Map<String, dynamic>> value,
    bool pickup,
  ) {
    final existing = pickup
        ? jobs.map<Object?>((job) => job['id']).toSet()
        : const <Object?>{};
    return [
      for (final job in value)
        {
          ...job,
          if (pickup &&
              job['status'] == 'pending' &&
              job['id'] != null &&
              !existing.contains(job['id']) &&
              (job['captureId'] is! String || captureOperator(job['captureId'] as String)['kind'] == null))
            'kind': 'pickup',
        },
    ];
  }

  /// RB-RUTA-040 P1: every new stop of the workday gets its fixed ID once.
  void _stampStopCodes() {
    final routeId = setup['workRouteId'] as String? ?? 'NATIVE-WORKSPACE-LOAD';
    final counters = setup['stopCodeCounters'];
    final current = counters is Map ? Map<String, dynamic>.from(counters) : null;
    final result = stampStopCodes(jobs, routeId: routeId, counters: current);
    // IDs booked for a load still being read belong to that load: an edit of
    // the previous workday never discards them.
    if (current != null && current['route'] != routeId && current['reserved'] is Map) return;
    setup = {...setup, 'stopCodeCounters': result};
  }

  /// RB-RUTA-040 P2: books the fixed ID of a stop when its first label is
  /// saved during the reading. A stop already in the workday keeps its ID.
  Future<({String code, int piece})> reserveStopCode({
    required String routeId,
    required String stopKey,
    required String? zone,
    String? captureId,
  }) async {
    late ({String code, int piece}) result;
    await _commit(() {
      if (setup['workRouteId'] == routeId) {
        final stop = jobs.where((j) => j[stopCodeKey] is String &&
            (j['stop'] == stopKey || j['stopBeforeCorrection'] == stopKey)).toList();
        if (stop.isNotEmpty) {
          final mine = stop.where((j) => captureId != null && j['captureId'] == captureId).firstOrNull;
          result = (code: stop.first[stopCodeKey] as String,
              piece: ((mine ?? stop.first)[stopPieceKey] as num?)?.toInt() ?? 1);
          return;
        }
      }
      final counters = setup['stopCodeCounters'];
      final booked = reserveStopCodeFor(stopKey: stopKey, zone: zone, routeId: routeId,
          captureId: captureId,
          counters: counters is Map ? Map<String, dynamic>.from(counters) : null);
      result = (code: booked.code, piece: booked.piece);
      setup = {...setup, 'stopCodeCounters': booked.counters};
    });
    return result;
  }

  String? get readingOperatorId => setup['readingOperatorId'] as String?;
  String? get readingOperatorName => setup['readingOperatorName'] as String?;

  Future<void> selectReadingOperator(String id, String name) => _commit(() {
    setup = {...setup, 'readingOperatorId': id, 'readingOperatorName': name};
  });

  /// Capture token is also the parcel id. Persist this binding before the OCR
  /// transaction, so retries and process restarts cannot reassign the parcel.
  Future<void> bindCaptureOperator(String captureId) {
    final id = readingOperatorId, name = readingOperatorName;
    final kind = _pickupCapture == null ? 'delivery' : 'pickup';
    return _commit(() {
      final bindings = Map<String, dynamic>.from(
        setup['captureOperators'] as Map? ?? const {});
      if (bindings.containsKey(captureId)) return;
      if (id == null || name == null) {
        throw StateError('Selecciona el operador antes de leer paquetes.');
      }
      bindings[captureId] = {'carrierId': id, 'carrierName': name, 'kind': kind};
      setup = {...setup, 'captureOperators': bindings};
    });
  }

  Map<String, dynamic> captureOperator(String captureId) {
    final bindings = setup['captureOperators'] as Map? ?? const {};
    final binding = bindings[captureId];
    return binding is Map ? Map<String, dynamic>.from(binding) : {};
  }

  /// RB-RUTA-041: observations noted on the «Leído» strip, by capture,
  /// until the reading is imported into the workday. Only about the package.
  Map<String, dynamic> captureObservation(String captureId) {
    final notes = setup['captureObservations'] as Map? ?? const {};
    final note = notes[captureId];
    return note is Map ? Map<String, dynamic>.from(note) : {};
  }

  Future<void> setCaptureObservation(String captureId, List<String> tags, String text,
      {ParcelWindow? window}) =>
      _commit(() {
        final clean = text.trim();
        final shortText = clean.length > 60 ? clean.substring(0, 60) : clean;
        final note = {
          'observationTags': [...tags],
          'observations': shortText,
          'observationsEnabled': shortText.isNotEmpty,
          // F4: null removes it from the package too.
          'parcelWindow': window?.toJson(),
        };
        final notes = Map<String, dynamic>.from(setup['captureObservations'] as Map? ?? const {});
        if (tags.isEmpty && shortText.isEmpty && window == null) {
          notes.remove(captureId);
        } else {
          notes[captureId] = note;
        }
        setup = {...setup, 'captureObservations': notes};
        // A package already in the workday takes it at once.
        jobs = [
          for (final job in jobs)
            if (job['captureId'] == captureId && job['resolved'] != true) {...job, ...note} else job,
        ];
      });

  /// Imported jobs carry their observations; the copy by capture is removed
  /// (minimisation).
  Future<void> clearCaptureObservations(Iterable<String> captureIds) => _commit(() {
    final notes = Map<String, dynamic>.from(setup['captureObservations'] as Map? ?? const {});
    if (notes.isEmpty) return;
    for (final id in captureIds) {
      notes.remove(id);
    }
    setup = {...setup, 'captureObservations': notes};
  });

  /// RB-RUTA-042: stops the rider took out of a group of portals on foot,
  /// for this workday only.
  Set<String> get walkOff {
    final off = setup['walkOff'];
    if (off is! Map || off['workday'] != workdayId) return {};
    return {for (final stop in off['stops'] as List? ?? const []) if (stop is String) stop};
  }

  Future<void> takeOutOfWalk(Iterable<String> stops) => _commit(() {
    setup = {...setup, 'walkOff': {'workday': workdayId, 'stops': {...walkOff, ...stops}.toList()}};
  });

  /// Danny, 05-12-2026: «Agrupar» on a package card puts its portal back.
  Future<void> putBackInWalk(Iterable<String> stops) => _commit(() {
    setup = {...setup, 'walkOff': {'workday': workdayId,
        'stops': walkOff.difference(stops.toSet()).toList()}};
  });

  Future<void> setDeliveryMode(String mode) => _commit(() {
    if (!['optimized', 'location'].contains(mode)) throw ArgumentError.value(mode);
    setup = {...setup, 'deliveryMode': mode, 'deliveryModeRouteId': workdayId};
  });
  bool get deliveryByLocation => setup['deliveryMode'] == 'location' &&
      setup['deliveryModeRouteId'] == workdayId;

  Future<void> flush() => _writing;

  static bool validLayout(List<String> modules, List<String> shortcuts) =>
      modules.isNotEmpty &&
      modules.toSet().length == modules.length &&
      modules.every(moduleLabels.containsKey) &&
      shortcuts.length <= 4 &&
      shortcuts.toSet().length == shortcuts.length &&
      shortcuts.every(shortcutLabels.containsKey) &&
      (!modules.contains('quick') || shortcuts.isNotEmpty);

  Future<void> load() async {
    if (memoryOnly) return;
    var raw = readData != null
        ? await readData!()
        : await _preferences!.getString(persistenceKey);
    if (raw == null) return;
    // ADR-003 §26.1: sealed with the Keystore key; a plain copy from an
    // earlier version is sealed at the next save.
    final sealed = raw.startsWith(DataVault.prefix);
    if (sealed) raw = await DataVault.open(raw);
    _restore(jsonDecode(raw) as Map<String, dynamic>);
    if (!sealed && readData == null && DataVault.available) await _commit(() {});
    // DEC-2026-008: RiderBiz never keeps the recipient's name. Names saved
    // by earlier versions are erased from the local data on load.
    if (_eraseRecipientNames()) await _commit(() {});
    // RB-RUTA-040 P1: a load read with an earlier version gets its IDs once.
    if (jobs.any((j) => j['stop'] is String && j[stopCodeKey] is! String)) {
      await _commit(_stampStopCodes);
    }
    notifyListeners();
  }

  bool _eraseRecipientNames() {
    var erased = false;
    void strip(Map job) {
      if (job.containsKey('recipient')) {
        job.remove('recipient');
        erased = true;
      }
    }
    for (final job in jobs) {
      strip(job);
    }
    for (final load in workloadHistory) {
      for (final job in (load['jobs'] as List? ?? const [])) {
        if (job is Map) strip(job);
      }
    }
    for (final closure in (setup['workdayClosures'] as List? ?? const [])) {
      for (final job in ((closure as Map)['jobs'] as List? ?? const [])) {
        if (job is Map) strip(job);
      }
    }
    return erased;
  }

  void _restore(Map<String, dynamic> d) {
    if (d['version'] != 1) {
      throw const FormatException('Unsupported workspace version');
    }
    setup = Map<String, dynamic>.from(d['setup'] as Map? ?? {});
    zones = (d['zones'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    workloadHistory = (d['workloadHistory'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    jobs = (d['jobs'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    name = d['name'] as String? ?? '';
    photoPath = d['photo'] as String?;
    appearance = d['appearance'] as String? ?? 'system';
    if (!['system', 'light', 'dark'].contains(appearance)) {
      appearance = 'system';
    }
    largeText = d['largeText'] == true;
    reduceMotion = d['reduceMotion'] == true;
    autoLight = d['autoLight'] != false;
    sound = d['sound'] != false;
    haptic = d['haptic'] != false;
    mapsOverlay = ['on', 'off'].contains(d['mapsOverlay']) ? d['mapsOverlay'] as String : 'ask';
    navigator = d['navigator'] == 'waze' ? 'waze' : 'google_maps';
    shiftStarted = d['shiftStarted'] == true;
    final m = List<String>.from(d['modules'] as List? ?? modules);
    final s = List<String>.from(d['shortcuts'] as List? ?? shortcuts);
    if (validLayout(m, s)) {
      modules =
          d['dashboardLayoutVersion'] == null &&
              listEquals(m, _previousDefaultModules)
          ? [...m, 'team']
          : m;
      shortcuts = d['dashboardShortcutsVersion'] == null &&
              listEquals(s, _previousDefaultShortcuts)
          ? List.of(defaultShortcuts)
          : s;
    }
    expenses = (d['expenses'] as List? ?? [])
        .map((e) => WorkExpense.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    suggestions = (d['suggestions'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    notifyListeners();
  }

  Map<String, Object?> _data() => {
    'version': 1,
    'setup': setup,
    'zones': zones,
    'jobs': jobs,
    'workloadHistory': workloadHistory,
    'name': name,
    'photo': photoPath,
    'appearance': appearance,
    'largeText': largeText,
    'reduceMotion': reduceMotion,
    'autoLight': autoLight,
    'sound': sound,
    'haptic': haptic,
    'mapsOverlay': mapsOverlay,
    'navigator': navigator,
    'shiftStarted': shiftStarted,
    'dashboardLayoutVersion': 2,
    'modules': modules,
    'dashboardShortcutsVersion': 1,
    'shortcuts': shortcuts,
    'expenses': expenses.map((e) => e.toJson()).toList(),
    'suggestions': suggestions,
  };
  Future<void> _commit(void Function() mutate) {
    final next = _writing.then((_) async {
      final previous = jsonEncode(_data());
      try {
        mutate();
        final encoded = jsonEncode(_data());
        if (!memoryOnly) {
          if (writeData != null) {
            await writeData!(encoded);
          } else {
            await _preferences!.setString(persistenceKey,
                DataVault.available ? await DataVault.seal(encoded) : encoded);
          }
        }
        notifyListeners();
      } catch (_) {
        _restore(jsonDecode(previous) as Map<String, dynamic>);
        rethrow;
      }
    });
    _writing = next.catchError((Object _) {});
    return next;
  }

  /// Carga recomendada: where the route of the day starts, the place the
  /// van is loaded (rounded, one per day, the last 5; ADR-003).
  Future<void> recordLoadPoint(RouteCoordinate at, {DateTime? now}) {
    final points = LoadAdvice.withPoint(setup['loadPoints'] as List? ?? const [], at, now ?? DateTime.now());
    if (points.length == (setup['loadPoints'] as List?)?.length) return Future.value();
    return _commit(() => setup = {...setup, 'loadPoints': points});
  }

  /// The result of today's analysis (or none), replacing the previous one.
  Future<void> saveLoadAdvice(LoadAdvice? advice) => _commit(() {
    setup = {...setup}..remove('loadAdvice');
    if (advice != null) setup['loadAdvice'] = advice.toJson();
  });

  /// «Mantener actual»: not shown again for this load point and van.
  Future<void> keepLoad(LoadAdvice advice) =>
      _commit(() => setup = {...setup, 'loadAdviceKept': advice.keptKey});

  /// «Aplicar recomendación»: same zones, the areas swapped.
  Future<void> applyLoadAdvice(LoadAdvice advice) => _commit(() {
    zones = advice.apply(zones);
    setup = {...setup}..remove('loadAdvice');
  });

  Future<void> saveSetup(Map<String, dynamic> value) =>
      _commit(() => setup = Map.from(value));
  Future<void> updateSimulationSetup(
    Map<String, dynamic> Function(Map<String, dynamic>) update,
  ) {
    if (!isSimulation) throw StateError('Simulation store required');
    return _commit(() => setup = update(Map<String, dynamic>.from(setup)));
  }

  Future<void> resetSimulation({
    required Map<String, dynamic> configuration,
    required List<Map<String, dynamic>> scenarioZones,
    required List<Map<String, dynamic>> scenarioJobs,
    required List<Map<String, dynamic>> history,
    required List<WorkExpense> scenarioExpenses,
  }) {
    if (!isSimulation) throw StateError('Simulation store required');
    return _commit(() {
      setup = Map<String, dynamic>.from(configuration);
      zones = scenarioZones
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
      jobs = scenarioJobs.map((row) => Map<String, dynamic>.from(row)).toList();
      _stampStopCodes();
      workloadHistory = history;
      expenses = scenarioExpenses;
      suggestions = [];
      shiftStarted = true;
      name = 'Alex · Repartidor de prueba';
      photoPath = null;
    });
  }

  Future<void> saveZones(List<Map<String, dynamic>> value) => _commit(
    () => zones = value.map((e) => Map<String, dynamic>.from(e)).toList(),
  );
  Future<void> saveVehicleLayout(
    List<Map<String, dynamic>> value,
    Map<String, dynamic> reference,
  ) => _commit(() {
    zones = value.map((e) => Map<String, dynamic>.from(e)).toList();
    setup = {...setup, 'vehicleLayout': Map<String, dynamic>.from(reference)};
  });
  Future<void> reviewStopAddress(String workday, String stop, {required String address,
    required String cp, required String locality}) => _commit(() {
      if (workdayClosed || workdayId != workday) throw StateError('La jornada ha cambiado.');
      final affected = jobs.where((job) => job['stop'] == stop && job['status'] == 'pending' &&
          job['fixture'] != true && job['coordinatesVerified'] != true);
      if (affected.isEmpty) throw StateError('La parada ya no está pendiente.');
      for (final job in affected) {
        job.addAll({'address': address, 'cp': cp, 'locality': locality, 'addressReviewed': true});
      }
    });

  Future<void> locateStopAddress(String workday, String stop, {required String address,
    required String cp, required String locality, required String country,
    required double latitude, required double longitude, bool approximate = false,
    String source = 'device'}) => _commit(() {
      if (workdayClosed || workdayId != workday) return;
      // A stop is one street and portal (canonicalStopStreet): every package
      // of it takes the position, whatever spacing, type or floor its own
      // text has («C. ULZAMA 23 1D», «Calle Ulzama 23, 2A»).
      for (final job in jobs.where((j) => j['stop'] == stop && j['status'] == 'pending' &&
          j['fixture'] != true && j['coordinatesVerified'] != true &&
          (j['cp'] as String? ?? '').trim() == cp && (j['country'] ?? 'ES') == country &&
          ((j['address'] as String? ?? '').trim() == address ||
              (stop.startsWith('ADDRESS:') &&
                  canonicalStopStreet('${j['address'] ?? ''}') == canonicalStopStreet(address))))) {
        // Approximate: the map knows the street but not that portal.
        job.addAll({'lat': latitude, 'lon': longitude, 'coordinatesVerified': true,
          'coordinateSource': approximate ? 'street_level_address_lookup'
              : source == 'cartociudad' ? 'cartociudad_address_lookup' : 'verified_address_lookup',
          'positionApproximate': approximate});
      }
    });

  /// RiderBiz corrected a misread street by itself (one unambiguous match in
  /// the read postcode, locality and portal). The read text is kept so the
  /// correction stays visible and can be undone in one tap.
  Future<void> autoCorrectStopAddress(String workday, String stop, {required String fromAddress,
    required String fromCp, required String fromLocality, required String address, required String cp,
    required String locality, required String country, required double latitude,
    required double longitude}) => _commit(() {
      if (workdayClosed || workdayId != workday) return;
      _countAutofix('applied');
      for (final job in jobs.where((j) => j['stop'] == stop && j['status'] == 'pending' &&
          // Every package of this stop: two packages of one address may have
          // been read with different spacing or a different letter.
          j['fixture'] != true && j['coordinatesVerified'] != true &&
          (j['cp'] as String? ?? '').trim() == fromCp && (j['country'] ?? 'ES') == country)) {
        job['addressBeforeCorrection'] = {
          'address': job['address'], 'cp': job['cp'], 'locality': job['locality'],
          if (job.containsKey('lat')) 'lat': job['lat'], if (job.containsKey('lon')) 'lon': job['lon'],
          if (job.containsKey('coordinateSource')) 'coordinateSource': job['coordinateSource'],
        };
        job.addAll({'address': address, 'cp': cp, 'locality': locality,
          'lat': latitude, 'lon': longitude, 'coordinatesVerified': true,
          'coordinateSource': 'auto_corrected_address', 'addressAutoCorrected': true,
          // The corrected address joins the stop of the same portal, if any.
          'stopBeforeCorrection': job['stop'], 'stop': _restop(job['stop'] as String, address)});
      }
    });

  /// Restores the text read on the label and leaves the stop unlocated again.
  static String _restop(String stop, String address) {
    final parts = stop.split(':');
    if (parts.length < 5 || parts.first != 'ADDRESS') return stop;
    return '${parts.take(4).join(':')}:${canonicalStopStreet(address)}';
  }

  /// ADR-012 metric: automatic street corrections applied and undone by the
  /// rider (counts only; target: undone < 0,1 % of applied).
  Map<String, int> get autofixStats => {
    for (final e in (setup['autofixStats'] as Map? ?? const {}).entries) '${e.key}': (e.value as num).toInt(),
  };
  void _countAutofix(String kind) {
    final stats = autofixStats;
    stats[kind] = (stats[kind] ?? 0) + 1;
    setup = {...setup, 'autofixStats': stats};
  }

  Future<void> undoStopAutoCorrection(String workday, String stop) => _commit(() {
      if (workdayClosed || workdayId != workday) return;
      _countAutofix('undone');
      for (final job in jobs.where((j) => j['stop'] == stop && j['status'] == 'pending' &&
          j['addressAutoCorrected'] == true && j['addressBeforeCorrection'] is Map)) {
        final before = Map<String, dynamic>.from(job['addressBeforeCorrection'] as Map);
        job..remove('lat')..remove('lon')..remove('coordinateSource')
          ..remove('addressAutoCorrected')..remove('addressBeforeCorrection');
        // The rider declined it: never re-apply it automatically for this stop.
        job.addAll({...before, 'coordinatesVerified': false, 'autoCorrectionDeclined': true,
          if (job['stopBeforeCorrection'] is String) 'stop': job['stopBeforeCorrection']});
        job.remove('stopBeforeCorrection');
      }
    });

  /// The rider keeps the automatic correction; the trace of its source stays.
  Future<void> acceptStopAutoCorrection(String workday, String stop) => _commit(() {
      if (workdayClosed || workdayId != workday) return;
      for (final job in jobs.where((j) => j['stop'] == stop && j['addressAutoCorrected'] == true)) {
        job..remove('addressAutoCorrected')..['addressReviewed'] = true;
      }
    });

  Future<void> saveJobs(List<Map<String, dynamic>> value) {
    final pickup = _pickupCapture != null;
    return _commit(() {
      if (workdayClosed) {
        throw StateError('La jornada está cerrada. Abre una nueva carga.');
      }
      jobs = _copyCapturedJobs(value, pickup);
      _stampStopCodes();
    });
  }

  String get workdayId =>
      setup['workRouteId'] as String? ?? 'NATIVE-WORKSPACE-LOAD';
  List<Map<String, dynamic>> get workdayClosures =>
      (setup['workdayClosures'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
  Map<String, dynamic>? get currentWorkdayClosure =>
      workdayClosures.where((c) => c['id'] == workdayId).firstOrNull;
  bool get workdayClosed => currentWorkdayClosure != null;

  Future<void> recordWorkResult(
    Object id,
    String outcome, {
    Map<String, dynamic> billing = const {},
    DateTime? at,
    bool retryLater = false,
    bool allowRetryOutcome = false,
  }) => _commit(() => _applyWorkResult(id, outcome, billing: billing, at: at,
      retryLater: retryLater, allowRetryOutcome: allowRetryOutcome));

  /// RB-RUTA-040 P3: several packages of one stop resolved together, in one
  /// write. Each keeps its own event, operator and tariff; if one cannot be
  /// saved, none is (Danny approved, 30/11/2026).
  /// RB-PUNTO-001: networks (ids of pickup_networks.dart) where the rider
  /// may leave a pending package, switched on per operator with one tap.
  Set<String> get pickupNetworks => {
    for (final id in (setup['pickupNetworks'] as List? ?? const [])) if (id is String) id,
  };

  /// The network of [operatorName] when the rider switched it on.
  PickupNetwork? enabledPickupNetwork(String? operatorName) {
    final network = pickupNetworkFor(operatorName);
    return network != null && pickupNetworks.contains(network.id) ? network : null;
  }

  Future<void> setPickupNetwork(String id, bool enabled) => _commit(() {
    final ids = pickupNetworks;
    enabled ? ids.add(id) : ids.remove(id);
    setup = {...setup, 'pickupNetworks': ids.toList()..sort()};
  });

  Future<void> recordWorkResults(
    List<({Object id, String outcome, Map<String, dynamic> billing})> results, {
    DateTime? at,
  }) => _commit(() {
    if (results.map((r) => r.id).toSet().length != results.length) {
      throw StateError('Paquete repetido.');
    }
    final now = at ?? DateTime.now();
    for (final r in results) {
      _applyWorkResult(r.id, r.outcome, billing: r.billing, at: now,
          allowRetryOutcome: true);
    }
  });

  void _applyWorkResult(
    Object id,
    String outcome, {
    Map<String, dynamic> billing = const {},
    DateTime? at,
    bool retryLater = false,
    bool allowRetryOutcome = false,
  }) {
    if (workdayClosed) throw StateError('La jornada está cerrada.');
    final index = jobs.indexWhere((j) => j['id'] == id);
    if (index < 0) throw StateError('Paquete desconocido.');
    final job = jobs[index];
    final pickup = job['kind'] == 'pickup';
    final retryCompletion = allowRetryOutcome &&
        job['resolved'] != true &&
        ['absent', 'not_collected'].contains(job['status']);
    if ((job['status'] != 'pending' && !retryCompletion) ||
        !(pickup ? ['collected', 'not_collected'] : ['delivered', 'absent', deliveredAtPoint])
            .contains(outcome)) {
      throw StateError('El resultado requiere un servicio pendiente.');
    }
    final now = (at ?? DateTime.now()).toIso8601String();
    final complete = ['delivered', 'collected', deliveredAtPoint].contains(outcome);
    jobs[index] = {
      ...job,
      if (complete) ...billing,
      'status': outcome,
      if (retryLater && !complete) ...{'retryToday': true, 'resolved': false},
      if (complete) ...{'retryToday': false, 'resolved': true},
      'updatedAt': now,
      if (complete) 'completedAt': now,
      'attempts': [
        ...(job['attempts'] as List? ?? []),
        {'action': 'result', 'outcome': outcome, 'at': now},
      ],
    };
    if (complete && !isSimulation) {
      jobs[index] = WorkdaySummary.withoutRecipient(jobs[index]);
      _purgeRecipientHistory(jobs[index]['rescheduleKey'] as String?);
    }
  }

  /// Final failure belongs to this day. The operator assigns any future work.
  Future<void> returnWorkJobToOperator(Object id, {DateTime? at}) =>
      _commit(() => _applyReturnToOperator(id, at: at));

  /// RB-RUTA-040 P4: every unresolved service returned to its operator in one
  /// write at the close of the day. Same record as one by one: not effected,
  /// no income and no date; the operator reassigns day and rider.
  Future<void> returnWorkJobsToOperator(Iterable<Object> ids, {DateTime? at}) =>
      _commit(() {
        final now = at ?? DateTime.now();
        for (final id in ids) {
          _applyReturnToOperator(id, at: now);
        }
      });

  void _applyReturnToOperator(Object id, {DateTime? at}) {
    if (workdayClosed) throw StateError('La jornada está cerrada.');
    final index = jobs.indexWhere((job) => job['id'] == id);
    if (index < 0) throw StateError('Paquete desconocido.');
    final job = jobs[index];
    if (job['resolved'] == true ||
        !['pending', 'absent', 'not_collected'].contains(job['status'])) {
      throw StateError('El servicio ya tiene un resultado definitivo.');
    }
    final now = (at ?? DateTime.now()).toIso8601String();
    final pickup = job['kind'] == 'pickup';
    jobs[index] = {
      ...job,
      'status': pickup ? 'not_collected' : 'absent',
      'resolved': true,
      'retryToday': false,
      'returnedToOperator': !pickup,
      'operatorReassignment': true,
      'returnedAt': now,
      'updatedAt': now,
      'attempts': [
        ...(job['attempts'] as List? ?? []),
        {'action': 'return_to_operator', 'previousStatus': job['status'], 'at': now},
      ],
    }..remove('scheduledFor')..remove('completedAt');
    if (!isSimulation) {
      jobs[index] = WorkdaySummary.withoutRecipient(jobs[index]);
      _purgeRecipientHistory(job['rescheduleKey'] as String?);
    }
  }

  Future<void> saveWorkObservation(Object id, {bool? enabled, String? text, List<String>? tags}) =>
      _commit(() {
        final index = jobs.indexWhere((job) => job['id'] == id);
        if (workdayClosed || index < 0 || jobs[index]['resolved'] == true ||
            !['pending', 'absent', 'not_collected'].contains(jobs[index]['status'])) {
          throw StateError('El servicio no admite cambios.');
        }
        jobs[index] = {
          ...jobs[index],
          'observationsEnabled': ?enabled,
          'observations': ?text?.trim(),
          'observationTags': ?tags, // RB-RUTA-041
        };
      });

  Future<void> decideWorkRetry(Object id, {required bool retryToday}) =>
      _commit(() {
        if (workdayClosed) throw StateError('La jornada está cerrada.');
        final index = jobs.indexWhere((j) => j['id'] == id);
        if (index < 0 ||
            !['absent', 'not_collected'].contains(jobs[index]['status']) ||
            jobs[index]['resolved'] == true) {
          throw StateError('El servicio no admite esta decisión.');
        }
        jobs[index] = {
          ...jobs[index],
          'retryToday': retryToday,
          'resolved': !retryToday,
        };
        if (!retryToday && !isSimulation) {
          jobs[index] = WorkdaySummary.withoutRecipient(jobs[index]);
          _purgeRecipientHistory(jobs[index]['rescheduleKey'] as String?);
        }
      });

  void _purgeRecipientHistory(String? key) {
    if (key == null) return;
    workloadHistory = [
      for (final load in workloadHistory)
        {
          ...load,
          'jobs': [
            for (final raw in load['jobs'] as List? ?? [])
              if (raw['rescheduleKey'] == key)
                WorkdaySummary.withoutRecipient(
                  Map<String, dynamic>.from(raw as Map),
                )
              else
                raw,
          ],
        },
    ];
  }

  Future<void> retryWorkJob(Object id, {DateTime? at}) => _commit(() {
    if (workdayClosed) throw StateError('La jornada está cerrada.');
    final index = jobs.indexWhere((j) => j['id'] == id);
    if (index < 0) throw StateError('Paquete desconocido.');
    final job = jobs[index];
    if (!['absent', 'not_collected'].contains(job['status']) ||
        job['resolved'] == true) {
      throw StateError('Solo se reintentan servicios no efectuados.');
    }
    final now = (at ?? DateTime.now()).toIso8601String();
    jobs[index] = {
      ...job,
      'status': 'pending',
      'resolved': false,
      'retryToday': false,
      'updatedAt': now,
      'attempts': [
        ...(job['attempts'] as List? ?? []),
        {'action': 'retry', 'previousStatus': job['status'], 'at': now},
      ],
    }..remove('completedAt');
  });

  Future<void> rescheduleWorkJob(Object id, DateTime date, {DateTime? at}) =>
      _commit(() {
        if (workdayClosed) throw StateError('La jornada está cerrada.');
        final now = at ?? DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final target = DateTime(date.year, date.month, date.day);
        if (!target.isAfter(today)) {
          throw ArgumentError('Selecciona un día posterior a hoy.');
        }
        final index = jobs.indexWhere((j) => j['id'] == id);
        if (index < 0) throw StateError('Paquete desconocido.');
        final job = jobs[index];
        if (!['pending', 'absent', 'not_collected'].contains(job['status']) ||
            job['resolved'] == true) {
          throw StateError('Solo se reprograman servicios no efectuados.');
        }
        jobs[index] = {
          ...job,
          'status': 'rescheduled',
          'scheduledFor': target.toIso8601String(),
          'rescheduleKey': job['rescheduleKey'] ?? '$workdayId:${job['id']}',
          'updatedAt': now.toIso8601String(),
          'attempts': [
            ...(job['attempts'] as List? ?? []),
            {
              'action': 'reschedule',
              'previousStatus': job['status'],
              'scheduledFor': target.toIso8601String(),
              'at': now.toIso8601String(),
            },
          ],
        }..remove('completedAt');
      });

  Future<void> beginNextWorkday({DateTime? at}) => _commit(() {
    if (!workdayClosed && jobs.isNotEmpty) {
      throw StateError('Cierra la jornada actual primero.');
    }
    final now = at ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final latest = <String, Map<String, dynamic>>{};
    for (final job in [
      ...workloadHistory.expand(
        (h) => (h['jobs'] as List? ?? []).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      ),
      ...jobs,
    ]) {
      final key = job['rescheduleKey'];
      if (key is String) latest[key] = job;
    }
    final due = latest.entries.where((entry) {
      final date = DateTime.tryParse(
        entry.value['scheduledFor'] as String? ?? '',
      );
      return entry.value['status'] == 'rescheduled' &&
          date != null &&
          !DateTime(date.year, date.month, date.day).isAfter(today);
    });
    final next = [
      for (final entry in due)
        {
          ...withoutStopCode(entry.value),
          'id': 'NEXT-${entry.key}',
          'originalId': entry.value['originalId'] ?? entry.value['id'],
          'status': 'pending',
          'updatedAt': now.toIso8601String(),
          'attempts': [
            ...(entry.value['attempts'] as List? ?? []),
            {'action': 'activate_rescheduled', 'at': now.toIso8601String()},
          ],
        },
    ];
    workloadHistory = [
      ...workloadHistory,
      {'id': workdayId, 'jobs': jobs, 'archivedAt': now.toIso8601String()},
    ];
    setup = {
      ...setup,
      'workRouteId':
          'WORKDAY-${now.microsecondsSinceEpoch}-${workloadHistory.length}',
      'simulationReadIds': <Object>[],
    };
    jobs = next;
    _stampStopCodes();
    shiftStarted = true;
  });

  /// Prices the services of closed days that have no amount with tariffs
  /// completed later. Returns how many services were priced.
  Future<int> applyLaterTariffs(
      Map<String, LaterTariff> tariffs,
      {DateTime? at}) async {
    var priced = 0;
    await _commit(() {
      final now = at ?? DateTime.now();
      final updated = [
        for (final closure in workdayClosures)
          () {
            final next = WorkdaySummary.withLaterTariffs(closure, tariffs, now);
            if (next == null) return closure;
            priced += (next['tariffsAppliedAfterClose'] as int) - ((closure['tariffsAppliedAfterClose'] as int?) ?? 0);
            return next;
          }(),
      ];
      if (priced > 0) setup = {...setup, 'workdayClosures': updated};
      // The same services also live in the current load and the load history,
      // which «Cuentas» reads: they take the tariff too (only when they have
      // no amount at all; a priced service is never touched).
      bool price(Map<String, dynamic> job) {
        final tariff = tariffs[job['carrierId']];
        final unit = job['kind'] == 'pickup' ? tariff?.pickup : tariff?.delivery;
        if (tariff == null || unit == null || job['fixture'] == true || !WorkdaySummary.unpriced(job)) return false;
        job.addAll({'tariffId': tariff.id, 'tariffVersionSnapshot': tariff.version,
          'unitPriceMinorSnapshot': unit, 'currencySnapshot': tariff.currency,
          'vatIncludedSnapshot': tariff.vatIncluded,
          'tariffAppliedAfterClose': now.toIso8601String()});
        return true;
      }
      for (final job in jobs) {
        if (price(job)) priced++;
      }
      for (final load in workloadHistory) {
        for (final raw in (load['jobs'] as List? ?? const [])) {
          if (raw is Map<String, dynamic> && price(raw)) priced++;
        }
      }
    });
    return priced;
  }

  Future<Map<String, dynamic>> closeWorkday({DateTime? at}) async {
    late Map<String, dynamic> closed;
    await _commit(() {
      final existing = currentWorkdayClosure;
      if (existing != null) {
        closed = existing;
        return;
      }
      final unresolved = jobs.any(
        (j) =>
            ![
              'delivered',
              'collected',
              deliveredAtPoint,
              'cancelled',
              'rescheduled',
            ].contains(j['status']) &&
            j['resolved'] != true,
      );
      if (unresolved) {
        throw StateError(
          'Resuelve los pendientes como efectuados o devueltos al operador antes de cerrar.',
        );
      }
      final now = at ?? DateTime.now();
      final start = DateTime(now.year, now.month, now.day);
      final allocated = workdayClosures
          .expand((c) => (c['expenses'] as List? ?? []))
          .map((e) => e['id'])
          .toSet();
      closed = WorkdaySummary.build(
        id: workdayId,
        worker: name,
        jobs: jobs,
        at: now,
        simulation: isSimulation,
        role: setup['role'] as String? ?? 'owner',
        vat: (rate: VatEstimate.rateForAreas(setup['areas'])),
        expenses: expenses
            .where(
              (e) =>
                  !allocated.contains(e.id) &&
                  !e.date.isBefore(start) &&
                  !e.date.isAfter(now) &&
                  (setup['role'] != 'employee' || !e.ownerOnly),
            )
            .toList(),
      );
      setup = {
        ...setup,
        'workdayClosures': [...workdayClosures, closed],
        // F5: the streets in the order they were delivered (no portal).
        if (!isSimulation) 'usualStreets': UsualOrder.learn(
            [for (final s in (setup['usualStreets'] as List? ?? const [])) '$s'],
            [for (final j in jobs) if (j['fixture'] != true) j]),
      }..remove('captureObservations'); // RB-RUTA-041: never kept past the day
      shiftStarted = false;
    });
    return Map<String, dynamic>.from(closed);
  }

  Future<void> replaceWorkload(
    List<Map<String, dynamic>> value,
    String routeId,
  ) {
    final pickup = _pickupCapture != null;
    return _commit(() {
      if (jobs.isNotEmpty && setup['workRouteId'] != routeId) {
        workloadHistory = [
          ...workloadHistory,
          {
            'id': setup['workRouteId'],
            'jobs': jobs,
            'archivedAt': DateTime.now().toIso8601String(),
          },
        ];
      }
      if (workdayClosures.any((c) => c['id'] == routeId)) {
        throw StateError(
          'La carga ya está cerrada. Utiliza una nueva jornada.',
        );
      }
      setup = {...setup, 'workRouteId': routeId};
      jobs = _copyCapturedJobs(value, pickup);
      _stampStopCodes();
    });
  }

  Future<void> saveProfile(String visibleName, String? path) {
    if (visibleName.trim().isEmpty || visibleName.trim().length > 60) {
      throw ArgumentError('Indica un nombre de hasta 60 caracteres.');
    }
    return _commit(() {
      name = visibleName.trim();
      photoPath = path;
    });
  }

  Future<void> saveLayout(List<String> m, List<String> s) {
    if (!validLayout(m, s)) throw ArgumentError('Distribución no válida');
    return _commit(() {
      modules = List.of(m);
      shortcuts = List.of(s);
    });
  }

  Future<void> savePreferences({
    String? theme,
    bool? text,
    bool? motion,
    bool? light,
    bool? audio,
    bool? vibration,
    String? overlay,
    String? navigatorApp,
  }) => _commit(() {
    if (navigatorApp != null && ['google_maps', 'waze'].contains(navigatorApp)) navigator = navigatorApp;
    if (overlay != null && ['ask', 'on', 'off'].contains(overlay)) mapsOverlay = overlay;
    if (theme != null) appearance = theme;
    if (text != null) largeText = text;
    if (motion != null) reduceMotion = motion;
    if (light != null) autoLight = light;
    if (audio != null) sound = audio;
    if (vibration != null) haptic = vibration;
  });
  Future<void> startShift() => _commit(() {
    if (workdayClosed) {
      throw StateError('Abre una nueva jornada desde el resumen.');
    }
    shiftStarted = true;
  });
  Future<void> addExpense(WorkExpense expense) {
    if (expense.minor <= 0) throw ArgumentError('Gasto no válido');
    return _commit(() {
      if (expenses.any((e) => e.id == expense.id)) {
        throw ArgumentError('Gasto duplicado');
      }
      expenses = [...expenses, expense];
    });
  }

  Future<void> saveSuggestion(
    String title,
    String description,
    String category,
  ) {
    if (title.trim().isEmpty || description.trim().isEmpty) {
      throw ArgumentError('Completa la propuesta');
    }
    return _commit(
      () => suggestions = [
        ...suggestions,
        {
          'title': title.trim(),
          'description': description.trim(),
          'category': category,
          'state': 'local_draft',
          'date': DateTime.now().toIso8601String(),
        },
      ],
    );
  }
}
