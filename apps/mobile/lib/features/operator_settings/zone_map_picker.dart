import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../postal/postal_resolver.dart';

/// One tappable area of the map: a municipality of Navarra or a neighbourhood
/// of Pamplona, with the postcodes it covers and, once resolved against the
/// postal catalogue, the exact localities it marks.
class ZoneArea {
  ZoneArea(this.name, this.cps, this.rings, {this.id, this.placeKeys = const {}, this.caption, this.barrios = const []});
  /// Text written on the map instead of the name (postcode areas).
  final String? caption;
  /// Pamplona neighbourhoods inside a postcode area (GeoPamplona).
  final List<String> barrios;
  /// INE number of the municipality inside Navarra (Pamplona is 201); null
  /// for the neighbourhoods.
  final int? id;
  final String name;
  final List<String> cps;
  final List<List<Offset>> rings; // (lon, lat)
  /// Localities of the postal catalogue that a tap on this area marks.
  final Set<String> placeKeys;

  ZoneArea withPlaces(Set<String> keys, {String? caption}) =>
      ZoneArea(name, cps, rings, id: id, placeKeys: keys, caption: caption ?? this.caption, barrios: barrios);

  /// INE code of the municipality (31201 for Pamplona), as in the territory
  /// catalogue of the work areas.
  String? get ineCode => id == null ? null : '31${id!.toString().padLeft(3, '0')}';

  /// Name as shown on the map: bilingual names go on two lines.
  late final String label = caption ?? name.split(RegExp(r'\s*/\s*')).join('\n');

  /// From the longest to the shortest text, so every area that is seen on
  /// the map carries at least its postcode (Danny, 30/11/2026).
  late final List<String> labelVariants = () {
    if (caption == null) {
      final first = name.split(RegExp(r'\s*/\s*')).first;
      return {label, first}.toList();
    }
    final lines = caption!.split('\n');
    final cp = lines.first;
    final names = lines.length > 1 ? lines[1].replaceAll(RegExp(r'\s*\+\d+$'), '') : '';
    final firstName = names.split(' · ').first;
    return {caption!, if (firstName.isNotEmpty) '$cp\n$firstName', cp}.toList();
  }();

  late final Rect bounds = () {
    var minX = 180.0, minY = 90.0, maxX = -180.0, maxY = -90.0;
    for (final r in rings) {
      for (final p in r) {
        minX = math.min(minX, p.dx); maxX = math.max(maxX, p.dx);
        minY = math.min(minY, p.dy); maxY = math.max(maxY, p.dy);
      }
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }();

  /// A point inside the area where its name is written: the middle of the
  /// widest inner stretch of the largest ring at the height of its centroid.
  late final Offset labelPoint = () {
    final ring = rings.reduce((a, b) => _area(a).abs() >= _area(b).abs() ? a : b);
    final c = _centroid(ring);
    if (_inside(c, ring)) return c;
    final xs = <double>[];
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final a = ring[i], b = ring[j];
      if ((a.dy > c.dy) != (b.dy > c.dy)) xs.add((b.dx - a.dx) * (c.dy - a.dy) / (b.dy - a.dy) + a.dx);
    }
    xs.sort();
    var best = c;
    var width = -1.0;
    for (var i = 0; i + 1 < xs.length; i += 2) {
      if (xs[i + 1] - xs[i] > width) {
        width = xs[i + 1] - xs[i];
        best = Offset((xs[i] + xs[i + 1]) / 2, c.dy);
      }
    }
    return best;
  }();

  /// Fixed points inside the area where its name may go: the label point
  /// first, then others spread over the area, so a name stays put on the map
  /// while panning and moves to another of them when its point leaves the
  /// screen (Danny, 30/11/2026).
  late final List<Offset> labelCandidates = () {
    final out = [labelPoint];
    const steps = 8;
    final inner = <Offset>[
      for (var i = 0; i < steps; i++)
        for (var j = 0; j < steps; j++)
          Offset(bounds.left + bounds.width * (i + .5) / steps, bounds.top + bounds.height * (j + .5) / steps),
    ].where(contains).toList()
      ..sort((a, b) => (a - labelPoint).distanceSquared.compareTo((b - labelPoint).distanceSquared));
    final gap = bounds.shortestSide / 4;
    for (final p in inner) {
      if (out.length >= 9) break;
      if (out.every((q) => (q - p).distance >= gap)) out.add(p);
    }
    return out;
  }();

  bool contains(Offset p) => bounds.inflate(1e-9).contains(p) && rings.any((r) => _inside(p, r));

  static double _area(List<Offset> r) {
    var s = 0.0;
    for (var i = 0, j = r.length - 1; i < r.length; j = i++) {
      s += r[j].dx * r[i].dy - r[i].dx * r[j].dy;
    }
    return s / 2;
  }

  static Offset _centroid(List<Offset> r) {
    final a = _area(r);
    if (a.abs() < 1e-15) {
      return Offset(r.map((p) => p.dx).reduce((x, y) => x + y) / r.length,
          r.map((p) => p.dy).reduce((x, y) => x + y) / r.length);
    }
    var cx = 0.0, cy = 0.0;
    for (var i = 0, j = r.length - 1; i < r.length; j = i++) {
      final f = r[j].dx * r[i].dy - r[i].dx * r[j].dy;
      cx += (r[j].dx + r[i].dx) * f;
      cy += (r[j].dy + r[i].dy) * f;
    }
    return Offset(cx / (6 * a), cy / (6 * a));
  }

  static bool _inside(Offset p, List<Offset> ring) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final a = ring[i], b = ring[j];
      if ((a.dy > p.dy) != (b.dy > p.dy) &&
          p.dx < (b.dx - a.dx) * (p.dy - a.dy) / (b.dy - a.dy) + a.dx) {
        inside = !inside;
      }
    }
    return inside;
  }
}

/// A town, village or concejo of the Nomenclátor de Navarra (IDENA), at its
/// real place on the map (Danny, 03/12/2026).
class ZonePlace {
  ZonePlace(this.name, this.municipalityId, this.point, this.population);
  final String name;
  /// INE number of its municipality inside Navarra (Pamplona is 201).
  final int municipalityId;
  final Offset point; // (lon, lat)
  final int population;

  /// Name as written on the map: the first form of a bilingual name.
  late final String label = name.split(RegExp(r'\s*/\s*')).first;

  /// Large towns are written first and in bold.
  bool get major => population >= ZoneLabelLayout.majorPopulation;
}

class ZoneMapData {
  const ZoneMapData(this.municipalities, this.barrios, this.attribution,
      [this.postcodes = const [], this.places = const []]);
  final List<ZoneArea> municipalities, barrios;
  /// Official postcode areas, one for each postcode of each municipality
  /// (IDENA): what a tap marks when the map is zoomed in (30/11/2026).
  final List<ZoneArea> postcodes;
  /// Towns and villages, most inhabitants first (03/12/2026).
  final List<ZonePlace> places;
  final List<String> attribution;

  static ZoneMapData parse(String source, {String? placesSource}) {
    final doc = jsonDecode(source) as Map<String, dynamic>;
    List<ZoneArea> areas(List<dynamic> items) => [
      for (final m in items.cast<Map<String, dynamic>>())
        ZoneArea(m['name'] as String, (m['cps'] as List).cast<String>(), [
          for (final r in (m['rings'] as List))
            [for (final p in (r as List)) Offset((p[0] as num).toDouble(), (p[1] as num).toDouble())],
        ], id: (m['id'] as num?)?.toInt()),
    ];
    final municipalities = areas(doc['municipalities'] as List);
    final nameOf = {for (final m in municipalities) m.id: m.name};
    final postcodes = [
      for (final m in (doc['postcodeAreas'] as List? ?? const []).cast<Map<String, dynamic>>())
        if (nameOf[(m['municipalityId'] as num).toInt()] != null)
          ZoneArea(nameOf[(m['municipalityId'] as num).toInt()]!, [m['cp'] as String], [
            for (final r in (m['rings'] as List))
              [for (final p in (r as List)) Offset((p[0] as num).toDouble(), (p[1] as num).toDouble())],
          ], id: (m['municipalityId'] as num).toInt(), barrios: (m['barrios'] as List? ?? const []).cast<String>()),
    ];
    final attribution = (doc['attribution'] as List).cast<String>().toList();
    final places = <ZonePlace>[];
    if (placesSource != null) {
      final extra = jsonDecode(placesSource) as Map<String, dynamic>;
      // Cited right after the municipal outlines, which come from the same service.
      attribution.insertAll(math.min(1, attribution.length), (extra['attribution'] as List).cast<String>());
      for (final p in (extra['places'] as List).cast<Map<String, dynamic>>()) {
        final id = (p['m'] as num).toInt();
        if (nameOf[id] == null) continue;
        final at = p['p'] as List;
        places.add(ZonePlace(p['n'] as String, id, Offset((at[0] as num).toDouble(), (at[1] as num).toDouble()),
            (p['h'] as num).toInt()));
      }
      places.sort((a, b) => b.population.compareTo(a.population));
    }
    return ZoneMapData(municipalities, areas(doc['pamplonaBarrios'] as List), attribution, postcodes, places);
  }

  /// Without the towns file the map still works, with the areas alone.
  static Future<ZoneMapData> load() async {
    final source = await rootBundle.loadString('assets/geo/navarra_zones.json');
    String? places;
    try {
      places = await rootBundle.loadString('assets/geo/navarra_places.json');
    } catch (_) {
      places = null;
    }
    return parse(source, placesSource: places);
  }

  /// Name compared without accents, spelling or article: «Urroz Villa /
  /// Urrotz» and «Urroz-Villa», «Urraúl Alto» and «Urraul Alto», «El Busto»
  /// and «Busto, El» are the same municipality.
  static String _norm(String name) {
    const plain = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'à': 'a', 'è': 'e', 'ò': 'o'};
    var n = name.split('/').first.toLowerCase();
    n = n.split('').map((c) => plain[c] ?? c).join();
    // «Busto, El» and «El Busto», «Arcos, Los» and «Los Arcos».
    n = n.replaceAll(RegExp(r',\s*(el|la|los|las)\s*$'), '').replaceAll(RegExp(r'^(el|la|los|las)\s+'), '');
    return n.replaceAll(RegExp(r'[^a-zñ]+'), ' ').trim();
  }

  /// Gives every area the localities a tap marks (30/11/2026). Many
  /// postcodes are shared by several municipalities: a municipality marks
  /// only its own localities of those postcodes, and a Pamplona
  /// neighbourhood only Pamplona's. When the catalogue has none of its own,
  /// the area marks every locality of its postcodes.
  ZoneMapData resolve(PostalCatalog catalog, String Function(PostalPlace) keyOf) {
    Set<String> keys(ZoneArea a, String municipality, {bool fallback = true}) {
      final all = [for (final cp in a.cps) ...catalog.lookup('ES', cp)];
      final own = all.where((p) => _norm(p.municipality) == _norm(municipality));
      return {for (final p in own.isEmpty && fallback ? all : own) keyOf(p)};
    }
    final pamplona = municipalities.where((m) => _norm(m.name) == 'pamplona').firstOrNull?.name ?? 'Pamplona';
    String caption(ZoneArea a, Set<String> placeKeys) {
      final names = a.barrios.isNotEmpty
          ? [for (final b in a.barrios) b.split(RegExp(r'\s*/\s*')).first]
          // Largest towns first (more streets in the catalogue): Mutilva
          // before the small villages of Aranguren.
          : ([for (final p in catalog.places) if (placeKeys.contains(keyOf(p))) p]
                ..sort((x, y) => y.streetNames.length != x.streetNames.length
                    ? y.streetNames.length.compareTo(x.streetNames.length)
                    : x.locality.compareTo(y.locality)))
              .map((p) => p.locality.split(RegExp(r'\s*/\s*')).first)
              .toSet()
              .toList();
      final shown = names.take(3).join(' · ');
      return '${a.cps.first}\n$shown${names.length > 3 ? ' +${names.length - 3}' : ''}';
    }
    return ZoneMapData([for (final m in municipalities) m.withPlaces(keys(m, m.name))],
        [for (final b in barrios) b.withPlaces(keys(b, pamplona))], attribution, [
      for (final p in postcodes)
        () {
          // A postcode area marks only its municipality's localities, never
          // those of a neighbour with the same postcode.
          final k = keys(p, p.name, fallback: false);
          return p.withPlaces(k, caption: caption(p, k));
        }(),
    ], places);
  }
}

/// What a name on the map stands for; each kind has its own look.
enum ZoneLabelKind {
  /// Municipality name inside its outline (whole map).
  municipality,
  /// Town of 5000 inhabitants or more, at its point, in bold.
  majorPlace,
  /// Village or concejo, at its point.
  place,
  /// Pamplona neighbourhood inside its outline, in italics.
  barrio,
  /// Postcode in a small tag, only when the tag fits inside its area.
  postcode,
}

/// A name placed on screen. [dot] is the point of a town; [slot] says on
/// which side of it the name went (0 right, 1 left, 2 above, 3 below).
class ZoneLabel {
  const ZoneLabel(this.kind, this.text, this.rect, {this.area, this.place, this.dot, this.slot = 0});
  final ZoneLabelKind kind;
  final String text;
  final Rect rect;
  final ZoneArea? area;
  final ZonePlace? place;
  final Offset? dot;
  final int slot;

  /// The map item it names, to keep its place between frames.
  Object get key => area ?? place!;
}

/// Where a name was in the previous frame: [point] in map coordinates.
typedef ZoneLabelMemory = ({Offset point, String text, int slot});

/// Where the names go at a given zoom.
///
/// 03/12/2026 (Danny: «solo aparecen los códigos postales y algunos no
/// están dentro de su ubicación»): no name leaves its area any more, towns
/// and villages are written at their real place, the Pamplona neighbourhoods
/// inside their outline, and the postcode goes in a tag only where it fits.
class ZoneLabelLayout {
  static const detailZoom = 3.0;
  static const majorPopulation = 5000;
  static const dotRadius = 2.6;

  /// [sizes] gives the size of a text on screen; [toScreen] and [toGeo]
  /// convert between (lon, lat) and the screen at the current zoom.
  /// [names]: zoomed in, the towns, neighbourhoods and postcodes are written
  /// instead of the municipalities; [showDetail]: the postcode areas are on
  /// the map, so their tags are written too.
  static List<ZoneLabel> place({
    required ZoneMapData data,
    required Offset Function(Offset geo) toScreen,
    required Offset Function(Offset screen) toGeo,
    required Size Function(String text, ZoneLabelKind kind) sizes,
    required Rect viewport,
    required bool names,
    required bool showDetail,
    Map<Object, ZoneLabelMemory> previous = const {},
    List<Rect> reserved = const [],
  }) {
    final screen = viewport.deflate(2);
    final placed = <ZoneLabel>[];
    // [reserved]: room of the buttons over the map.
    final taken = <Rect>[...reserved];
    bool onScreen(Rect r) => screen.contains(r.topLeft) && screen.contains(r.bottomRight);
    bool free(Rect r) => !taken.any((t) => t.overlaps(r));
    // A name written in an area stays wholly inside it, never over a
    // neighbour. A neighbourhood name, which marks nothing, may round a
    // corner of its outline, but its centre lines stay inside.
    bool inside(ZoneArea a, Rect r, ZoneLabelKind kind) => [
          r.center, r.centerLeft, r.centerRight, r.topCenter, r.bottomCenter,
          if (kind != ZoneLabelKind.barrio) ...[r.topLeft, r.topRight, r.bottomLeft, r.bottomRight],
        ].every((c) => a.contains(toGeo(c)));

    List<ZoneArea> visible(List<ZoneArea> areas, {double minSide = 0}) {
      final out = <({ZoneArea area, double size})>[];
      for (final a in areas) {
        final box = Rect.fromPoints(toScreen(a.bounds.topLeft), toScreen(a.bounds.bottomRight));
        if (!box.overlaps(viewport) || box.shortestSide < minSide) continue;
        out.add((area: a, size: box.width * box.height));
      }
      out.sort((x, y) => y.size.compareTo(x.size));
      return [for (final e in out) e.area];
    }

    /// Writes the first of [texts] that fits at a fixed point of [a]: the
    /// point and text of the previous frame first, so names do not hop
    /// while panning.
    void inArea(ZoneArea a, List<String> texts, ZoneLabelKind kind) {
      final last = previous[a];
      final ordered = [
        if (last != null && texts.contains(last.text)) last.text,
        ...texts.where((t) => t != last?.text),
      ];
      final fixed = [?last?.point, ...a.labelCandidates];
      // When the fixed points are off screen or taken, points of the part
      // of the area that is on screen.
      List<Offset>? extra;
      List<Offset> more() {
        final box = Rect.fromPoints(toScreen(a.bounds.topLeft), toScreen(a.bounds.bottomRight)).intersect(screen);
        if (box.width < 24 || box.height < 12) return const [];
        const n = 6;
        return [
          for (var i = 0; i < n; i++)
            for (var j = 0; j < n; j++)
              toGeo(Offset(box.left + box.width * (i + .5) / n, box.top + box.height * (j + .5) / n)),
        ].where(a.contains).toList()
          ..sort((x, y) => (toScreen(x) - box.center).distanceSquared.compareTo((toScreen(y) - box.center).distanceSquared));
      }
      for (final text in ordered) {
        final size = sizes(text, kind);
        for (final c in [...fixed, ...extra ??= more()]) {
          final rect = Rect.fromCenter(center: toScreen(c), width: size.width, height: size.height);
          if (!onScreen(rect) || !free(rect.inflate(1)) || !inside(a, rect, kind)) continue;
          placed.add(ZoneLabel(kind, text, rect, area: a));
          taken.add(rect.inflate(1));
          return;
        }
      }
    }

    /// A town's name beside its point, on the side used in the previous frame first.
    void atPoint(ZonePlace p) {
      final s = toScreen(p.point);
      final dot = Rect.fromCircle(center: s, radius: dotRadius + 1);
      if (!onScreen(dot) || !free(dot)) return;
      final kind = p.major ? ZoneLabelKind.majorPlace : ZoneLabelKind.place;
      final size = sizes(p.label, kind);
      const gap = dotRadius + 3;
      final slots = [
        Rect.fromLTWH(s.dx + gap, s.dy - size.height / 2, size.width, size.height),
        Rect.fromLTWH(s.dx - gap - size.width, s.dy - size.height / 2, size.width, size.height),
        Rect.fromLTWH(s.dx - size.width / 2, s.dy - gap - size.height, size.width, size.height),
        Rect.fromLTWH(s.dx - size.width / 2, s.dy + gap, size.width, size.height),
      ];
      final first = previous[p]?.slot ?? 0;
      for (final i in [first, ...[0, 1, 2, 3].where((i) => i != first)]) {
        final rect = slots[i];
        if (!onScreen(rect) || !free(rect.inflate(1))) continue;
        placed.add(ZoneLabel(kind, p.label, rect, place: p, dot: s, slot: i));
        taken
          ..add(dot)
          ..add(rect.inflate(1));
        return;
      }
    }

    if (!names) {
      // The whole map: the large towns at their point, then the names of
      // the municipalities that fit inside their outline.
      for (final p in data.places) {
        if (p.major && viewport.contains(toScreen(p.point))) atPoint(p);
      }
      for (final a in visible(data.municipalities, minSide: 12)) {
        inArea(a, a.labelVariants, ZoneLabelKind.municipality);
      }
      return placed;
    }

    // Pamplona is named by its neighbourhoods.
    final split = {if (data.barrios.isNotEmpty) 201};
    final towns = [
      for (final p in data.places)
        if (!split.contains(p.municipalityId) && viewport.contains(toScreen(p.point))) p,
    ];
    for (final p in towns.where((p) => p.major)) {
      atPoint(p);
    }
    for (final b in visible(data.barrios, minSide: 16)) {
      final name = b.name.split(RegExp(r'\s*/\s*')).first;
      inArea(b, {name, name.replaceAll('-', '-\n'), name.replaceAll(' ', '\n')}.toList(), ZoneLabelKind.barrio);
    }
    if (showDetail) {
      for (final a in visible(data.postcodes, minSide: 16)) {
        inArea(a, [a.cps.first], ZoneLabelKind.postcode);
      }
    }
    for (final p in towns.where((p) => !p.major)) {
      atPoint(p);
    }
    return placed;
  }
}

/// Map of Navarra (Danny, 27/11/2026): tap a municipality to mark its
/// localities; zoom in on Pamplona to tap its neighbourhoods. Offline data
/// (IDENA, GeoPamplona, CC BY 4.0), no map tiles.
///
/// 30/11/2026: the outlines are built once and only the names are drawn
/// while zooming, so the map no longer blocks; the names of municipalities
/// and neighbourhoods appear as soon as they fit.
///
/// 03/12/2026: zoomed in, the towns are named at their real place, the
/// Pamplona neighbourhoods inside their outline and the postcodes in a tag
/// that never leaves its area.
class ZoneMapPicker extends StatefulWidget {
  const ZoneMapPicker({
    required this.data,
    required this.selectedKeys,
    required this.onToggle,
    this.controller,
    this.detail = true,
    this.takenKeys = const {},
    super.key,
  });

  /// Resolved data ([ZoneMapData.resolve]).
  final ZoneMapData data;
  final Set<String> selectedKeys;
  /// The tapped area.
  final ValueChanged<ZoneArea> onToggle;
  final TransformationController? controller;
  /// Whether zooming in lets the rider tap each postcode area.
  final bool detail;
  /// Localities already used elsewhere (another load zone), shown apart.
  final Set<String> takenKeys;

  @override
  State<ZoneMapPicker> createState() => _ZoneMapPickerState();
}

class _ZoneMapPickerState extends State<ZoneMapPicker> {
  late final TransformationController _view = widget.controller ?? TransformationController();
  bool _showDetail = false;
  bool _names = false;
  bool _zoomed = false;
  double _strokeScale = 1;

  Size? _size;
  _Projection? _projection;
  List<Path> _municipalityPaths = const [], _detailPaths = const [];

  late final Rect _bounds = () {
    var r = widget.data.municipalities.first.bounds;
    for (final a in widget.data.municipalities) {
      r = r.expandToInclude(a.bounds);
    }
    return r;
  }();

  @override
  void initState() {
    super.initState();
    _view.addListener(_onView);
  }

  @override
  void dispose() {
    _view.removeListener(_onView);
    if (widget.controller == null) _view.dispose();
    super.dispose();
  }

  /// The outlines are redrawn only when the neighbourhoods appear or the
  /// zoom changes by a step, never on every frame of a pinch.
  void _onView() {
    final scale = _view.value.getMaxScaleOnAxis();
    final names = scale >= ZoneLabelLayout.detailZoom;
    final showDetail = widget.detail && names;
    final step = math.pow(2, (math.log(scale) / math.ln2 * 2).round() / 2).toDouble();
    final zoomed = scale > 1.01;
    if (showDetail != _showDetail || names != _names || step != _strokeScale || zoomed != _zoomed) {
      setState(() {
        _showDetail = showDetail;
        _names = names;
        _strokeScale = step;
        _zoomed = zoomed;
      });
    }
  }

  void _layout(Size size) {
    if (size == _size) return;
    _size = size;
    final projection = _projection = _Projection(_bounds, size);
    Path path(ZoneArea a) {
      final p = Path();
      for (final r in a.rings) {
        p.addPolygon([for (final q in r) projection.toScreen(q)], true);
      }
      return p;
    }
    _municipalityPaths = [for (final m in widget.data.municipalities) path(m)];
    _detailPaths = [for (final b in widget.data.postcodes) path(b)];
  }

  void _tap(TapUpDetails d) {
    final geo = _projection!.toGeo(d.localPosition);
    if (_showDetail) {
      final barrio = widget.data.postcodes.where((b) => b.contains(geo)).firstOrNull;
      if (barrio != null) {
        widget.onToggle(barrio);
        return;
      }
    }
    final area = widget.data.municipalities.where((m) => m.contains(geo)).firstOrNull;
    if (area != null) widget.onToggle(area);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final height = box.maxHeight.isFinite ? box.maxHeight : box.maxWidth * .9;
    final size = Size(box.maxWidth, height);
    _layout(size);
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: size.width, height: size.height,
      child: ClipRect(child: Stack(children: [
        InteractiveViewer(
          key: const ValueKey('zone-map'),
          transformationController: _view,
          maxScale: 25,
          minScale: 1,
          child: GestureDetector(
            onTapUp: _tap,
            child: RepaintBoundary(child: CustomPaint(
              size: size,
              painter: _ZonePainter(widget.data, widget.selectedKeys, _municipalityPaths, _detailPaths,
                  showDetail: _showDetail, strokeScale: _strokeScale, colors: colors, taken: widget.takenKeys),
            )),
          ),
        ),
        IgnorePointer(child: CustomPaint(
          size: size,
          painter: _LabelPainter(widget.data, _view, _projection!,
              names: _names,
              showDetail: _showDetail,
              colors: colors,
              fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4)),
        )),
        if (_zoomed)
          Positioned(right: 4, bottom: 4, child: IconButton.filledTonal(
            key: const ValueKey('zone-map-reset'),
            tooltip: 'Ver toda Navarra',
            icon: const Icon(Icons.zoom_out_map),
            onPressed: () => _view.value = Matrix4.identity(),
          )),
      ])),
    );
  });
}

class _Projection {
  _Projection(this.bounds, this.size) {
    final k = math.cos(bounds.center.dy * math.pi / 180);
    final w = bounds.width * k, h = bounds.height;
    _scale = math.min(size.width / w, size.height / h);
    _k = k;
    _offset = Offset((size.width - w * _scale) / 2, (size.height - h * _scale) / 2);
  }
  final Rect bounds;
  final Size size;
  late final double _scale, _k;
  late final Offset _offset;

  Offset toScreen(Offset geo) =>
      Offset((geo.dx - bounds.left) * _k * _scale, (bounds.bottom - geo.dy) * _scale) + _offset;
  Offset toGeo(Offset p) {
    final q = p - _offset;
    return Offset(q.dx / (_k * _scale) + bounds.left, bounds.bottom - q.dy / _scale);
  }
}

const _lime = Color(0xFFC1F019);

class _ZonePainter extends CustomPainter {
  _ZonePainter(this.data, this.selected, this.municipalityPaths, this.detailPaths,
      {required this.showDetail, required this.strokeScale, required this.colors, this.taken = const {}});
  final ZoneMapData data;
  final Set<String> selected, taken;
  final List<Path> municipalityPaths, detailPaths;
  final bool showDetail;
  final double strokeScale;
  final ColorScheme colors;

  bool _on(ZoneArea a) => a.placeKeys.isNotEmpty && selected.containsAll(a.placeKeys);
  bool _partly(ZoneArea a) => a.placeKeys.any(selected.contains);

  @override
  void paint(Canvas canvas, Size size) {
    final full = Paint()..color = _lime.withValues(alpha: .75);
    final part = Paint()..color = _lime.withValues(alpha: .35);
    final empty = Paint()..color = colors.surfaceContainerHighest;
    final used = Paint()..color = colors.outline.withValues(alpha: .55);
    Paint fill(ZoneArea a) {
      final isTaken = !_partly(a) && a.placeKeys.isNotEmpty && taken.containsAll(a.placeKeys);
      return _on(a) ? full : _partly(a) ? part : isTaken ? used : empty;
    }
    // The municipal boundary is the strong line; the postcode boundary, a
    // fine one inside it (03/12/2026).
    final municipalLine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = (showDetail ? 1.6 : 1) / strokeScale
      ..color = colors.outline;
    if (!showDetail || detailPaths.isEmpty) {
      for (var i = 0; i < municipalityPaths.length; i++) {
        canvas.drawPath(municipalityPaths[i], fill(data.municipalities[i]));
        canvas.drawPath(municipalityPaths[i], municipalLine);
      }
      return;
    }
    final postcodeLine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8 / strokeScale
      ..color = colors.outlineVariant;
    final on = Paint()..color = _lime.withValues(alpha: .85);
    final partly = Paint()..color = _lime.withValues(alpha: .45);
    for (var i = 0; i < detailPaths.length; i++) {
      final a = data.postcodes[i];
      canvas.drawPath(detailPaths[i], _on(a) ? on : _partly(a) ? partly : empty);
      canvas.drawPath(detailPaths[i], postcodeLine);
    }
    for (final p in municipalityPaths) {
      canvas.drawPath(p, municipalLine);
    }
  }

  @override
  bool shouldRepaint(_ZonePainter old) =>
      old.showDetail != showDetail ||
      old.strokeScale != strokeScale ||
      old.colors != colors ||
      !identical(old.municipalityPaths, municipalityPaths) ||
      !setEquals(old.selected, selected) ||
      !setEquals(old.taken, taken);
}

/// Names in screen space, at a fixed size whatever the zoom; it repaints
/// with the zoom without rebuilding the map.
class _LabelPainter extends CustomPainter {
  _LabelPainter(this.data, this.view, this.projection,
      {required this.names,
      required this.showDetail,
      required this.colors,
      required this.textScaler,
      this.fontFamily})
      : super(repaint: view);
  final ZoneMapData data;
  final TransformationController view;
  final _Projection projection;
  final bool names, showDetail;
  final ColorScheme colors;
  final TextScaler textScaler;
  /// The app font (Poppins): a painter does not inherit it from the theme.
  final String? fontFamily;

  static const _chipPadding = Offset(10, 4);
  static final _cache = <String, (TextPainter, TextPainter?)>{};
  /// Where each name was in the last frame, in map coordinates.
  static Map<Object, ZoneLabelMemory> _previous = const {};
  static Object? _cacheKey;

  TextStyle _style(ZoneLabelKind kind) => switch (kind) {
        ZoneLabelKind.municipality => const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
        ZoneLabelKind.majorPlace => const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ZoneLabelKind.place => const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
        ZoneLabelKind.barrio =>
          const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, fontStyle: FontStyle.italic),
        ZoneLabelKind.postcode => const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
      };

  Color _color(ZoneLabelKind kind) => switch (kind) {
        ZoneLabelKind.barrio => colors.onSurfaceVariant,
        ZoneLabelKind.postcode => colors.surface,
        _ => colors.onSurface,
      };

  /// The text and, except for the postcode tags, its halo.
  (TextPainter, TextPainter?) _painters(String text, ZoneLabelKind kind) {
    final key = (colors.onSurface, colors.onSurfaceVariant, colors.surface, textScaler, fontFamily);
    if (_cacheKey != key) {
      for (final p in _cache.values) {
        p.$1.dispose();
        p.$2?.dispose();
      }
      _cache.clear();
      _cacheKey = key;
    }
    return _cache.putIfAbsent('${kind.index}:$text', () {
      final style = _style(kind).copyWith(height: 1.1, fontFamily: fontFamily);
      TextPainter make(TextStyle s) => TextPainter(
            text: TextSpan(text: text, style: s),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            textScaler: textScaler,
          )..layout();
      return (
        make(style.copyWith(color: _color(kind))),
        kind == ZoneLabelKind.postcode
            ? null
            : make(style.copyWith(foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..strokeJoin = StrokeJoin.round
              ..color = colors.surface)),
      );
    });
  }

  Size _size(String text, ZoneLabelKind kind) {
    final s = _painters(text, kind).$1.size;
    return kind == ZoneLabelKind.postcode ? s + _chipPadding : s;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final m = view.value;
    final inverse = Matrix4.tryInvert(m) ?? Matrix4.identity();
    final labels = ZoneLabelLayout.place(
      data: data,
      toScreen: (geo) => MatrixUtils.transformPoint(m, projection.toScreen(geo)),
      toGeo: (screen) => projection.toGeo(MatrixUtils.transformPoint(inverse, screen)),
      sizes: _size,
      viewport: Offset.zero & size,
      names: names,
      showDetail: showDetail,
      previous: _previous,
      // The «Ver toda Navarra» button, bottom right, once zoomed in.
      reserved: [if (m.getMaxScaleOnAxis() > 1.01) Rect.fromLTRB(size.width - 56, size.height - 56, size.width, size.height)],
    );
    _previous = {
      for (final l in labels)
        l.key: (
          point: projection.toGeo(MatrixUtils.transformPoint(inverse, l.rect.center)),
          text: l.text,
          slot: l.slot,
        ),
    };
    final dot = Paint()..color = colors.onSurface;
    final ring = Paint()..color = colors.surface;
    final chip = Paint()..color = colors.onSurface;
    for (final l in labels) {
      final (text, halo) = _painters(l.text, l.kind);
      if (l.dot != null) {
        final r = l.kind == ZoneLabelKind.majorPlace ? ZoneLabelLayout.dotRadius + .6 : ZoneLabelLayout.dotRadius;
        canvas.drawCircle(l.dot!, r + 1.2, ring);
        canvas.drawCircle(l.dot!, r, dot);
      }
      if (l.kind == ZoneLabelKind.postcode) {
        canvas.drawRRect(RRect.fromRectAndRadius(l.rect, Radius.circular(l.rect.height / 2)), chip);
        text.paint(canvas, l.rect.center - Offset(text.width / 2, text.height / 2));
        continue;
      }
      halo?.paint(canvas, l.rect.topLeft);
      text.paint(canvas, l.rect.topLeft);
    }
  }

  @override
  bool shouldRepaint(_LabelPainter old) =>
      old.names != names || old.showDetail != showDetail || old.colors != colors ||
      old.textScaler != textScaler || old.fontFamily != fontFamily || !identical(old.projection, projection);
}
