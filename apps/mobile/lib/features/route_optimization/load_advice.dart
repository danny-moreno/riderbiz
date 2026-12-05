import 'route_optimization_models.dart';
import 'route_placement.dart';
import 'zoned_route.dart';

/// Carga recomendada (Danny, 05-12-2026).
///
/// The rider sets up the van as usual. At the close of the second workday
/// (and later ones), with the
/// place where the route started (where the van is loaded) and the stops of
/// the last closed workday, RiderBiz checks whether the zones are loaded in
/// delivery order: what is delivered first next to the doors, what is
/// delivered last at the back. Only when it is not, and the better load
/// saves at least [RoutePlacement.relevantSaving], a recommendation is made.
/// Nothing is applied without the rider.
///
/// Personal data (ADR-003): the load point is the rider's own place of work,
/// kept on the phone rounded to about 100 m, one per workday, the last
/// [keptPoints]. The analysis is made on the day, with the stops being
/// delivered, and only its result is kept: zone labels, area ids and
/// minutes. No stop position or address is stored for it.
class LoadAdvice {
  LoadAdvice._({required this.saving, required this.areas, required this.moved,
      required this.first, required this.last, required this.point,
      this.day = '', this.zonesKey = ''});

  /// Day the advice was calculated and the van it was calculated for.
  final String day, zonesKey;

  Map<String, dynamic> toJson() => {
    'saving': saving.inSeconds, 'areas': areas, 'moved': moved,
    'first': first, 'last': last, 'point': point, 'day': day, 'zones': zonesKey,
  };

  static LoadAdvice? fromJson(Object? raw) {
    if (raw is! Map) return null;
    try {
      return LoadAdvice._(
        saving: Duration(seconds: raw['saving'] as int),
        areas: {
          for (final e in (raw['areas'] as Map).entries)
            '${e.key}': [for (final id in e.value as List) '$id'],
        },
        moved: [for (final m in raw['moved'] as List) '$m'],
        first: raw['first'] as String, last: raw['last'] as String,
        point: raw['point'] as String, day: raw['day'] as String? ?? '',
        zonesKey: raw['zones'] as String? ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  /// «Mantener actual» holds for this load point and this van only (Danny,
  /// 05-12-2026): adding or removing a zone, or moving a locality to
  /// another zone, makes RiderBiz recommend again at the next close.
  String get keptKey => '$point#$zonesKey';

  /// What identifies the van set-up: labels, drawing and areas.
  static String keyOfZones(List<Map<String, dynamic>> zones) => [
    for (final z in zones)
      '${z['label']}|${z['x']}|${z['y']}|${z['w']}|${z['h']}|${(z['areaIds'] as List? ?? const []).join(',')}',
  ].join(';');

  /// The advice to show when closing a workday (Danny, 05-12-2026: at the
  /// close of the second workday): made today, with a load point from an
  /// earlier workday too, for the van as it is now, and not kept by the
  /// rider for that load point and van.
  static LoadAdvice? toShow(Object? stored, List<Map<String, dynamic>> zones,
      DateTime now, {required List points, Object? kept}) {
    final advice = fromJson(stored);
    final today = _day(now);
    if (advice == null || advice.day != today) return null;
    if (!points.any((p) => p is Map && p['day'] is String && (p['day'] as String).compareTo(today) < 0)) {
      return null;
    }
    if (advice.zonesKey != keyOfZones(zones) || kept == advice.keptKey) return null;
    return advice;
  }

  static const keptPoints = 5;

  /// Travel saved per workday by loading in delivery order.
  final Duration saving;

  /// The work areas each zone label holds after the recommendation.
  final Map<String, List<String>> areas;

  /// Zone labels whose areas change.
  final List<String> moved;

  /// Zone delivered first (goes next to the doors) and last (at the back).
  final String first, last;

  /// Load point key the advice was made for.
  final String point;

  /// About 100 m: three decimals of a degree.
  static ({double lat, double lon}) round(RouteCoordinate at) => (
    lat: double.parse(at.latitude.toStringAsFixed(3)),
    lon: double.parse(at.longitude.toStringAsFixed(3)),
  );

  static String keyOf(num lat, num lon) =>
      '${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)}';

  /// The load points with today's added: one per day, the first of the day,
  /// the last [keptPoints] days.
  static List<Map<String, dynamic>> withPoint(List points, RouteCoordinate at, DateTime now) {
    final day = _day(now);
    final kept = [for (final p in points) if (p is Map) Map<String, dynamic>.from(p)];
    if (kept.any((p) => p['day'] == day)) return kept;
    final r = round(at);
    return [...kept, {'day': day, 'lat': r.lat, 'lon': r.lon}]
        .reversed.take(keptPoints).toList().reversed.toList();
  }

  /// The usual load point: the most frequent of the days before today.
  /// Null on the first workday.
  static RouteCoordinate? usualPoint(List points, DateTime now) {
    final today = _day(now);
    final count = <String, int>{};
    final at = <String, RouteCoordinate>{};
    for (final p in points) {
      if (p is! Map || p['day'] == today || p['lat'] is! num || p['lon'] is! num) continue;
      final key = keyOf(p['lat'] as num, p['lon'] as num);
      count[key] = (count[key] ?? 0) + 1;
      at[key] = RouteCoordinate(latitude: (p['lat'] as num).toDouble(),
          longitude: (p['lon'] as num).toDouble());
    }
    if (count.isEmpty) return null;
    final best = count.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    return at[best];
  }

  /// Zone label → how near the doors (the bottom of the drawing) it is.
  /// Null when a zone has no drawing.
  static Map<String, double>? doorDepth(List<Map<String, dynamic>> zones) {
    final depth = <String, double>{};
    for (final z in zones) {
      final label = '${z['label'] ?? ''}'.trim().toUpperCase();
      final y = z['y'], h = z['h'];
      if (label.isEmpty || y is! num || h is! num) return null;
      depth[label] = (y + h / 2).toDouble();
    }
    return depth;
  }

  /// The recommendation, or null when the load already follows the delivery
  /// order (or saves less than [RoutePlacement.relevantSaving]), when there
  /// is no previous workday or when the van has no drawing.
  static LoadAdvice? analyse({
    required List<Map<String, dynamic>> zones,
    required List jobs,
    required RouteCoordinate? point,
    DateTime? now,
  }) {
    if (point == null) return null;
    final depth = doorDepth(zones);
    if (depth == null) return null;
    final sums = <String, (double, double, int)>{};
    for (final j in jobs) {
      if (j is! Map || j['kind'] == 'pickup') continue;
      final label = '${j['zone'] ?? ''}'.trim().toUpperCase();
      final lat = j['lat'], lon = j['lon'];
      if (!depth.containsKey(label) || lat is! num || lon is! num) continue;
      final s = sums[label] ?? (0.0, 0.0, 0);
      sums[label] = (s.$1 + lat, s.$2 + lon, s.$3 + 1);
    }
    if (sums.length < 2) return null;
    final centres = {
      for (final e in sums.entries)
        e.key: RouteCoordinate(latitude: e.value.$1 / e.value.$3, longitude: e.value.$2 / e.value.$3),
    };
    // Loaded order: the zone nearest the doors is emptied first.
    final loaded = centres.keys.toList()
      ..sort((a, b) => depth[b]!.compareTo(depth[a]!));
    final best = ZonedRoute.zoneOrder(point, centres);
    Duration travel(List<String> order) =>
        RoutePlacement.estimate(point, order, centres, Duration.zero).travelDuration;
    final saving = travel(loaded) - travel(best);
    if (saving < RoutePlacement.relevantSaving) return null;
    final areasOf = {
      for (final z in zones)
        '${z['label']}'.trim().toUpperCase(): [
          for (final id in (z['areaIds'] as List? ?? const [])) '$id',
        ],
    };
    // Each slot, from the doors to the back, takes the areas of the zone
    // delivered in that turn. Zones without stops keep theirs.
    final next = {for (final e in areasOf.entries) e.key: e.value};
    for (var i = 0; i < loaded.length; i++) {
      next[loaded[i]] = areasOf[best[i]]!;
    }
    return LoadAdvice._(
      saving: saving,
      areas: next,
      moved: [for (var i = 0; i < loaded.length; i++) if (loaded[i] != best[i]) loaded[i]],
      first: best.first,
      last: best.last,
      point: keyOf(point.latitude, point.longitude),
      day: _day(now ?? DateTime.now()),
      zonesKey: keyOfZones(zones),
    );
  }

  /// The zones of the van with the recommendation applied: same labels,
  /// colours and drawing; only the areas change.
  List<Map<String, dynamic>> apply(List<Map<String, dynamic>> zones) => [
    for (final z in zones)
      {...z, 'areaIds': ?areas['${z['label']}'.trim().toUpperCase()]},
  ];

  static String _day(DateTime at) =>
      '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}';
}
