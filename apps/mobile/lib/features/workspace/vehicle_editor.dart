import '../../theme/riderbiz_more_menu.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import '../../theme/riderbiz_action_spacing.dart';

import 'workspace_components.dart';
import '../../theme/riderbiz_logo.dart';
import 'zone_color_picker.dart';
import 'vehicle_illustration.dart';
import 'zone_load_card.dart';
import 'workspace_store.dart';
import 'vehicle_reference.dart';
import 'work_area_map_screen.dart';
import '../postal/zone_scope_sync.dart';
import '../postal/postal_navarra_catalog.dart';
import '../capture_assignment/load_zone_sync.dart' as load_zones;
import '../capture_assignment/load_zone_sync.dart' show LoadZoneChange, captureKeysForArea;

export 'vehicle_illustration.dart' show VanPainter;

List<Map<String, dynamic>> proposedZones(List<Map<String, dynamic>> areas) {
  final count = math.min(4, areas.length);
  if (count == 0) return [];
  return List.generate(
    count,
    (i) => {
      'id': 'zone-${i + 1}',
      'name': 'Zona ${String.fromCharCode(65 + i)}',
      'label': '${String.fromCharCode(65 + i)}${i + 1}',
      'color': [0xFF22C8B7, 0xFFB9F227, 0xFF9AB5D9, 0xFFE7AE82][i],
      'areaIds': areas
          .asMap()
          .entries
          .where((e) => e.key % count == i)
          .map((e) => e.value['id'])
          .toList(),
      'x': i % 2 == 0 ? .04 : .67,
      'y': i < 2 ? .05 : .53,
      'w': .29,
      'h': count <= 2 ? .88 : .4,
      'target': 20,
    },
  );
}

/// Repair missing drawing coordinates in an editable copy; persistence remains explicit.
List<Map<String, dynamic>> zonesWithVehicleGeometry(
  List<Map<String, dynamic>> zones,
) {
  final rows = math.max(1, (zones.length / 2).ceil());
  final height = (.88 - .08 * (rows - 1)) / rows;
  return [
    for (final (i, original) in zones.indexed)
      {
        ...original,
        'x': original['x'] is num
            ? original['x']
            : i % 2 == 0
            ? .04
            : .67,
        'y': original['y'] is num
            ? original['y']
            : .05 + (i ~/ 2) * (height + .08),
        'w': original['w'] is num ? original['w'] : .29,
        'h': original['h'] is num ? original['h'] : height,
      },
  ];
}

bool validZoneDimensions(Object? value) {
  if (value == null) return true;
  if (value is! Map) return false;
  return value.entries.every((entry) =>
    const ['width', 'depth', 'height'].contains(entry.key) &&
    entry.value is num && (entry.value as num).isFinite && (entry.value as num) > 0);
}

class VehicleEditor extends StatefulWidget {
  const VehicleEditor({
    required this.store,
    this.initialZones,
    this.showLoad = false,
    this.syncReaderScope = syncZoneAreasToReaderScope,
    this.syncLoadZones = load_zones.syncLoadZones,
    super.key,
  });
  final WorkspaceStore store;
  final List<Map<String, dynamic>>? initialZones;
  final bool showLoad;
  /// Adds the localities of the given work areas to the reader scope and
  /// returns how many were added (cambio 1, 04-12-2026).
  final Future<int> Function(List<Map<String, dynamic>> areas) syncReaderScope;
  /// Gives the reader's load zones the localities chosen on the map
  /// (Danny, 05/12/2026: same map in «Personalizar zonas»).
  final Future<int> Function(List<LoadZoneChange> changes) syncLoadZones;
  @override
  State<VehicleEditor> createState() => _VehicleEditorState();
}

class _VehicleEditorState extends State<VehicleEditor> {
  late final List<Map<String, dynamic>> _zones = zonesWithVehicleGeometry(
    widget.initialZones ?? widget.store.zones,
  );
  late VehicleReference _reference = VehicleReference.fromSetup(
    widget.store.setup,
  );
  int _selected = 0;
  Offset? _origin;
  Offset? _touchDown;
  Map<String, dynamic>? _dragBase;
  String _tool = 'move';
  String? _error;
  bool _busy = false, _editing = false;
  StateSetter? _canvasRefresh;
  /// Work areas added from the map, saved with the layout.
  final List<Map<String, dynamic>> _newAreas = [];
  /// Area ids each zone had before its first change on the map.
  final Map<Map<String, dynamic>, List<String>> _areaIdsBefore = Map.identity();

  List<Map<String, dynamic>> get _areas => [
        for (final a in (widget.store.setup['areas'] as List? ?? [])) Map<String, dynamic>.from(a as Map),
        ..._newAreas,
      ];

  /// «Elegir en el mapa» (Danny, 30/11/2026): the municipalities of the
  /// selected zone, chosen on the map of Navarra.
  Future<void> _pickOnMap() async {
    final zone = _zones[_selected];
    final taken = <String, String>{
      for (final z in _zones)
        if (!identical(z, zone))
          for (final id in (z['areaIds'] as List? ?? const [])) '$id': '${z['label']}',
    };
    final result = await Navigator.of(context).push<WorkAreaMapResult>(MaterialPageRoute(
      builder: (_) => WorkAreaMapScreen(
        zoneLabel: '${zone['label']}',
        areaIds: [for (final id in (zone['areaIds'] as List? ?? const [])) '$id'],
        takenBy: taken,
      ),
    ));
    if (result == null || !mounted) return;
    _areaIdsBefore.putIfAbsent(zone, () => [for (final id in (zone['areaIds'] as List? ?? const [])) '$id']);
    _refresh(() {
      final known = {for (final a in _areas) a['id']};
      _newAreas.addAll(result.areas.where((a) => !known.contains(a['id'])));
      zone['areaIds'] = result.areaIds;
    });
    _syncReaderScope(ScaffoldMessenger.maybeOf(context), _assignedAreas([result.areaIds]));
  }

  /// Work areas assigned to the given zones' area ids.
  List<Map<String, dynamic>> _assignedAreas(Iterable<List<dynamic>> areaIds) {
    final ids = {for (final list in areaIds) for (final id in list) '$id'};
    return [for (final a in _areas) if (ids.contains('${a['id']}')) a];
  }

  /// The localities of the zones pass on their own to the reader, after the
  /// rider has gone on: never blocks, one line only when something was added.
  void _syncReaderScope(ScaffoldMessengerState? messenger, List<Map<String, dynamic>> areas) {
    if (areas.isEmpty) return;
    unawaited(() async {
      try {
        final text = readerScopeMessage(await widget.syncReaderScope(areas));
        if (text != null) messenger?.showSnackBar(SnackBar(content: Text(text)));
      } catch (_) {
        debugPrint('REAL_FLOW stage=zone_scope_sync result=error');
      }
    }());
  }

  /// The zones changed on the map: their localities now and those of the
  /// areas taken out.
  List<LoadZoneChange> _loadZoneChanges() {
    final byId = {for (final a in _areas) '${a['id']}': a};
    Set<String> keys(Iterable<String> ids) => {
          for (final id in ids)
            if (byId[id] != null) ...captureKeysForArea(riderbizNavarraPostalCatalog, byId[id]!),
        };
    return [
      for (final MapEntry(key: zone, value: before) in _areaIdsBefore.entries)
        if (_zones.any((z) => identical(z, zone)))
          () {
            final now = keys([for (final id in (zone['areaIds'] as List? ?? const [])) '$id']);
            return (label: '${zone['label']}', keys: now, dropped: keys(before).difference(now));
          }(),
    ];
  }

  /// Runs after the rider has gone on; never blocks the editor.
  void _syncLoadZones(List<LoadZoneChange> changes) {
    if (changes.isEmpty) return;
    _areaIdsBefore.clear();
    unawaited(widget.syncLoadZones(changes).then((_) {}, onError: (_) {
      debugPrint('REAL_FLOW stage=load_zone_sync result=error');
    }));
  }

  void _refresh(VoidCallback update) {
    if (!mounted) return;
    setState(update);
    _canvasRefresh?.call(() {});
  }

  bool _validBox(Map<String, dynamic> z) =>
      (z['w'] as num) >= .05 &&
      (z['h'] as num) >= .05 &&
      (z['x'] as num) >= 0 &&
      (z['y'] as num) >= 0 &&
      (z['x'] as num) + (z['w'] as num) <= 1.000001 &&
      (z['y'] as num) + (z['h'] as num) <= 1.000001;

  Future<void> _save() async {
    final labels = _zones
        .map((z) => '${z['label']}'.trim().toUpperCase())
        .toList();
    if (_zones.isEmpty ||
        labels.toSet().length != labels.length ||
        _zones.any(
          (z) =>
              !_validBox(z) ||
              !validZoneDimensions(z['dimensionsCm']) ||
              '${z['label']}'.trim().isEmpty ||
              '${z['name']}'.trim().isEmpty ||
              z['target'] is! int ||
              (z['target'] as int) < 1,
        )) {
      _refresh(
        () => _error = 'Cada zona necesita un nombre, una identificación única, un espacio dentro del plano, medidas válidas y un máximo de paquetes mayor que cero.',
      );
      return;
    }
    _refresh(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_newAreas.isNotEmpty) {
        await widget.store.saveSetup({...widget.store.setup, 'areas': _areas});
        _newAreas.clear();
      }
      await widget.store.saveVehicleLayout(_zones, _reference.toJson());
      final assigned = _assignedAreas([for (final z in _zones) z['areaIds'] as List? ?? const []]);
      final loadZones = _loadZoneChanges();
      if (mounted) {
        final messenger = ScaffoldMessenger.maybeOf(context);
        Navigator.pop(context, true);
        _syncReaderScope(messenger, assigned);
        _syncLoadZones(loadZones);
      }
    } catch (_) {
      if (mounted) {
        _refresh(
          () => _error = 'No se pudo guardar la distribución. Conservamos tu edición para reintentar.',
        );
      }
    } finally {
      if (mounted) _refresh(() => _busy = false);
    }
  }

  void _edit() => _refresh(() {
    _editing = true;
    if (_zones.isEmpty) {
      final areas = List<Map<String, dynamic>>.from(
        widget.store.setup['areas'] as List? ?? [],
      );
      _zones.addAll(proposedZones(areas));
    }
  });

  void _addZone() => _refresh(() {
    final index = _zones.length;
    var label = 'Z${index + 1}';
    while (_zones.any((z) => z['label'] == label)) {
      label = '${label}N';
    }
    _zones.add({
      'id': 'zone-${DateTime.now().microsecondsSinceEpoch}',
      'name': 'Zona ${index + 1}',
      'label': label,
      'color': defaultLoadZoneColors[index % defaultLoadZoneColors.length]
          .toARGB32(),
      'areaIds': <String>[],
      'x': .04,
      'y': .05,
      'w': .29,
      'h': .4,
      'target': 20,
    });
    _selected = index;
  });

  Offset _point(Offset local, Rect cargo) => Offset(
    ((local.dx - cargo.left) / cargo.width).clamp(0.0, 1.0),
    ((local.dy - cargo.top) / cargo.height).clamp(0.0, 1.0),
  );
  Rect _zoneRect(Map<String, dynamic> z) => Rect.fromLTWH(
    (z['x'] as num).toDouble(),
    (z['y'] as num).toDouble(),
    (z['w'] as num).toDouble(),
    (z['h'] as num).toDouble(),
  );
  void _selectAt(Offset point) {
    final hit = _zones.lastIndexWhere((z) => _zoneRect(z).contains(point));
    if (hit >= 0) _selected = hit;
  }

  void _panStart(DragStartDetails event, Rect cargo) {
    final local = _touchDown ?? event.localPosition;
    if (!cargo.contains(local)) {
      _origin = null;
      return;
    }
    final point = _point(local, cargo);
    _refresh(() {
      _selectAt(point);
      _origin = point;
      _dragBase = Map<String, dynamic>.from(_zones[_selected]);
    });
  }

  void _panUpdate(DragUpdateDetails event, Rect cargo) {
    final a = _origin, original = _dragBase;
    if (a == null || original == null) return;
    final b = _point(event.localPosition, cargo);
    final old = _zoneRect(original);
    _refresh(() {
      final z = _zones[_selected];
      if (_tool == 'move') {
        z['x'] = (old.left + b.dx - a.dx).clamp(0.0, 1 - old.width);
        z['y'] = (old.top + b.dy - a.dy).clamp(0.0, 1 - old.height);
      } else {
        z['w'] = (old.width + b.dx - a.dx).clamp(.05, 1 - old.left);
        z['h'] = (old.height + b.dy - a.dy).clamp(.05, 1 - old.top);
      }
    });
  }

  void _endDrag() {
    _origin = null;
    _touchDown = null;
    _dragBase = null;
  }

  Widget _preview({bool cargoOnly = false}) => LayoutBuilder(builder: (context, bounds) {
    final height = bounds.maxHeight;
    final width = bounds.maxWidth;
    return Center(child: Semantics(
      label: '${_reference.name}. ${_zones.isEmpty ? 'Ejemplo de cuatro zonas' : '${_zones.length} zonas'}. Cabina arriba y puertas traseras abajo.',
      child: SizedBox(width: width, height: height, child: LayoutBuilder(
        builder: (context, bounds) {
            final cargo = cargoOnly ? VanPainter.editorCargoBounds(bounds.biggest, _reference) : _reference.cargoBounds(bounds.biggest);
            final active = _editing && _zones.isNotEmpty;
            return GestureDetector(
              key: const Key('van-layout-preview'),
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onHorizontalDragDown: active
                  ? (event) => _touchDown = event.localPosition
                  : null,
              onVerticalDragDown: active
                  ? (event) => _touchDown = event.localPosition
                  : null,
              onTapDown: active
                  ? (event) {
                      if (cargo.contains(event.localPosition)) {
                        _refresh(
                          () => _selectAt(_point(event.localPosition, cargo)),
                        );
                      }
                    }
                  : null,
              onHorizontalDragStart: active
                  ? (event) => _panStart(event, cargo)
                  : null,
              onVerticalDragStart: active
                  ? (event) => _panStart(event, cargo)
                  : null,
              onHorizontalDragUpdate: active
                  ? (event) => _panUpdate(event, cargo)
                  : null,
              onVerticalDragUpdate: active
                  ? (event) => _panUpdate(event, cargo)
                  : null,
              onHorizontalDragEnd: active ? (_) => _endDrag() : null,
              onVerticalDragEnd: active ? (_) => _endDrag() : null,
              onHorizontalDragCancel: active ? _endDrag : null,
              onVerticalDragCancel: active ? _endDrag : null,
              child: CustomPaint(
                key: const Key('van-layout-paint'),
                painter: VanPainter(
                  _zones.isEmpty
                      ? proposedZones([
                          for (var i = 0; i < 4; i++) {'id': 'example-$i'},
                        ])
                      : _zones,
                  _zones.isEmpty ? -1 : _selected,
                  cargoOnly: cargoOnly,
                  reference: _reference,
                  dark: Theme.of(context).brightness == Brightness.dark,
                ),
                child: const SizedBox.expand(),
              ),
            );
        },
      )),
    ));
  });

  List<Widget> _loadCards() {
    final counts = <String, int>{};
    for (final job in widget.store.jobs) {
      counts.update(
        job['zone'].toString(),
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    return [
      if (counts.isNotEmpty) workHeading('Paquetes por zona'),
      for (final (index, entry) in counts.entries.indexed)
        ZoneLoadCard(
          label: entry.key,
          count: entry.value,
          color: loadZoneColor(_zones, entry.key, index),
        ),
    ];
  }

  Widget _optionRow(List<Widget> children) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(children: [
      for (final (i, child) in children.indexed) ...[
        if (i > 0) const SizedBox(width: 8), child,
      ],
    ]),
  );

  Widget _tools() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return _optionRow([
    for (final entry in const {
      'move': ('Mover', Icons.open_with),
      'resize': ('Cambiar tamaño', Icons.aspect_ratio),
    }.entries)
      ChoiceChip(
        key: ValueKey('van-tool-${entry.key}'), showCheckmark: false,
        selectedColor: scheme.secondary,
        labelStyle: TextStyle(
          fontFamily: theme.textTheme.labelLarge?.fontFamily,
          fontSize: 12,
          color: _tool == entry.key ? scheme.onSecondary : scheme.onSurface,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        avatar: Icon(entry.value.$2, size: 18,
          color: _tool == entry.key ? scheme.onSecondary : scheme.onSurface),
        label: Text(entry.value.$1, maxLines: 1, softWrap: false),
        selected: _tool == entry.key,
        onSelected: (_) => _refresh(() { _endDrag(); _tool = entry.key; }),
      ),
    ]);
  }

  Widget _zonePicker() => _optionRow([
    for (final (i, zone) in _zones.indexed)
      ChoiceChip(
        key: ValueKey('vehicle-zone-$i'), padding: const EdgeInsets.symmetric(horizontal: 4),
        label: Text('${zone['label']}', maxLines: 1, softWrap: false),
        selected: _selected == i,
        avatar: CircleAvatar(backgroundColor: Color(zone['color'] as int), radius: 6),
        onSelected: (_) => _refresh(() { _endDrag(); _selected = i; }),
      ),
  ]);

  Widget _colors() => _optionRow([
    for (final entry in const [
      ('Aqua', 0xFF22C8B7), ('Lima', 0xFFB9F227), ('Azul', 0xFF9AB5D9), ('Naranja', 0xFFE7AE82), ('Rosa', 0xFFE18EAD),
    ]) IconButton(tooltip: entry.$1,
      key: ValueKey('zone-color-${entry.$2}'),
      isSelected: _zones[_selected]['color'] == entry.$2,
      onPressed: () => _refresh(() => _zones[_selected]['color'] = entry.$2),
      icon: Icon(Icons.circle, color: Color(entry.$2), size: 32),
      selectedIcon: Icon(Icons.check_circle, color: Color(entry.$2), size: 32)),
  ]);

  Future<void> _personalizeColor() async {
    if (_zones.isEmpty) return;
    FocusScope.of(context).unfocus();
    final zone = _zones[_selected];
    final color = await showDialog<Color>(context: context,
      builder: (_) => ZoneColorPicker(initialColor: Color(zone['color'] as int)));
    if (mounted && color != null && _zones.contains(zone)) {
      _refresh(() => zone['color'] = color.toARGB32());
    }
  }

  Widget _customColorButton() => OutlinedButton.icon(
    key: const Key('personalize-zone-color'), onPressed: _personalizeColor,
    icon: const Icon(Icons.palette_outlined), label: const Text('Personalizar color'));

  Widget _colorRail() => Container(
    key: const Key('space-color-rail'), width: 64,
    decoration: BoxDecoration(border: Border.all(color: Theme.of(context).dividerColor),
      borderRadius: BorderRadius.circular(12)),
    child: SingleChildScrollView(child: Column(children: [
      const Padding(padding: EdgeInsets.only(top: 8), child: Text('Color', style: TextStyle(fontSize: 12))),
      for (final entry in const [
        ('Aqua', 0xFF22C8B7), ('Lima', 0xFFB9F227), ('Azul', 0xFF9AB5D9), ('Naranja', 0xFFE7AE82), ('Rosa', 0xFFE18EAD),
      ]) IconButton(tooltip: entry.$1, key: ValueKey('space-zone-color-${entry.$2}'),
        isSelected: _zones[_selected]['color'] == entry.$2,
        onPressed: () => _refresh(() => _zones[_selected]['color'] = entry.$2),
        icon: Icon(Icons.circle, color: Color(entry.$2), size: 28),
        selectedIcon: Icon(Icons.check_circle, color: Color(entry.$2), size: 28)),
      const Divider(height: 8),
      Tooltip(message: 'Personalizar color', child: InkWell(
        key: const Key('space-personalize-color'), onTap: _personalizeColor,
        borderRadius: BorderRadius.circular(8),
        child: const Padding(padding: EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          child: Column(children: [Icon(Icons.palette_outlined), SizedBox(height: 4),
            Text('Personalizar color', textAlign: TextAlign.center, style: TextStyle(fontSize: 10))])),
      )),
    ])),
  );

  Widget _spaceCanvas() => Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    if (_zones.isNotEmpty) ...[_colorRail(), const SizedBox(width: 6)],
    Expanded(child: _preview()),
  ]);

  Widget _referencePicker() => DropdownButtonFormField<String>(
    key: const Key('vehicle-reference'), initialValue: _reference.id, isExpanded: true,
    decoration: const InputDecoration(labelText: 'Referencia', isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
    items: [for (final model in VehicleReference.optionsForSetup(widget.store.setup)) DropdownMenuItem(
      value: model.id, child: Tooltip(message: model.name, child: Text(model.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
    )],
    onChanged: (id) {
      if (id != null) {
        _refresh(() { _endDrag(); _reference = VehicleReference.optionsForSetup(widget.store.setup).firstWhere((m) => m.id == id); });
      }
    },
  );

  Future<void> _openCanvas() async {
    FocusScope.of(context).unfocus();
    _endDrag();
    if (!_editing) _edit();
    try {
      await showDialog<void>(context: context, useSafeArea: false, builder: (dialogContext) =>
        StatefulBuilder(builder: (context, refresh) {
          _canvasRefresh = refresh;
          final controls = <Widget>[
            Text('Personalizar espacio', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4), _referencePicker(),
            const Padding(
              padding: EdgeInsets.only(top: 4, bottom: 2),
              child: Text(
                'Modelo orientativo para distribuir las zonas; comprueba las medidas reales de tu furgoneta.',
                key: Key('space-reference-note'),
                style: TextStyle(fontSize: 11),
              ),
            ),
            if (_zones.isNotEmpty) _zonePicker(), _tools(),
          ];
          final footer = OutlinedButton.icon(key: const Key('space-to-zone'),
            onPressed: () => Navigator.pop(dialogContext), icon: const Icon(Icons.tune),
            label: const Text('Personalizar zona'));
          return Dialog.fullscreen(child: Scaffold(
            key: const Key('personalize-space-screen'),
            appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context), leading: IconButton(tooltip: 'Volver a Personalizar zona', icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.pop(dialogContext)),
              title: RiderBizHeaderLogo(backgroundColor: Theme.of(context).scaffoldBackgroundColor),
            ),
            body: SafeArea(top: false, bottom: RiderBizActionSpacing.safeAreaBottom(context), child: Padding(
              padding: EdgeInsets.fromLTRB(10, 0, 10, RiderBizActionSpacing.bottom(context, fallback: 4)),
              child: LayoutBuilder(builder: (context, bounds) {
                if (bounds.maxHeight < 440 || MediaQuery.textScalerOf(context).scale(14) > 21) {
                  return SingleChildScrollView(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      ...controls, SizedBox(height: 460, child: _spaceCanvas()), footer,
                    ],
                  ));
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ...controls, Expanded(child: _spaceCanvas()), footer,
                ]);
              }),
            )),
          ));
        }),
      );
    } finally {
      _canvasRefresh = null;
      _endDrag();
    }
  }

  String _dimensionText(String field) {
    final dimensions = _zones[_selected]['dimensionsCm'];
    final value = dimensions is Map ? dimensions[field] : null;
    if (value == null) return '';
    if (value is num && value.isFinite && value == value.roundToDouble()) {
      return value.toStringAsFixed(0);
    }
    return '$value'.replaceAll('.', ',');
  }

  void _setDimension(String field, String text) {
    final zone = _zones[_selected];
    final existing = zone['dimensionsCm'];
    final dimensions = existing is Map ? Map<String, dynamic>.from(existing) : <String, dynamic>{};
    final input = text.trim();
    if (input.isEmpty) {
      dimensions.remove(field);
    } else {
      dimensions[field] = double.tryParse(input.replaceAll(',', '.')) ?? input;
    }
    if (dimensions.isEmpty) {
      zone.remove('dimensionsCm');
    } else {
      zone['dimensionsCm'] = dimensions;
    }
  }

  Widget _dimensions() => LayoutBuilder(builder: (context, bounds) {
    final fields = <Widget>[
      for (final entry in const [('width', 'Ancho'), ('depth', 'Fondo'), ('height', 'Alto')])
        TextFormField(
          key: ValueKey('zone-dimension-${entry.$1}-$_selected'),
          initialValue: _dimensionText(entry.$1),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: entry.$2, suffixText: 'cm'),
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (text) {
            if (text == null || text.trim().isEmpty) return null;
            final value = double.tryParse(text.trim().replaceAll(',', '.'));
            return value != null && value.isFinite && value > 0 ? null : 'Mayor que 0';
          },
          onChanged: (v) => _setDimension(entry.$1, v),
        ),
    ];
    if (bounds.maxWidth < 280 || MediaQuery.textScalerOf(context).scale(14) > 21) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, field) in fields.indexed) ...[if (i > 0) const SizedBox(height: 12), field],
      ]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (i, field) in fields.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: field)],
    ]);
  });

  Widget _areaSettings() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    if (_areas.isEmpty)
      workNote('Puedes guardar el plano. La asignación automática de paquetes necesita áreas de trabajo asociadas.'),
    Wrap(spacing: 8, runSpacing: 8, children: [
      for (final area in _areas)
        FilterChip(
          label: Text('${area['name']} · ${(area['cps'] as List? ?? []).join(', ')}'),
          selected: (_zones[_selected]['areaIds'] as List).contains(area['id']),
          onSelected: (on) => _refresh(() {
            final ids = List<String>.from(_zones[_selected]['areaIds'] as List);
            if (on) { if (!ids.contains(area['id'])) ids.add(area['id'] as String); }
            else { ids.remove(area['id']); }
            _zones[_selected]['areaIds'] = ids;
          }),
        ),
    ]),
  ]);

  Widget _zoneFields() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    TextFormField(
      key: ValueKey('zone-label-$_selected'), initialValue: '${_zones[_selected]['label']}', maxLength: 12,
      decoration: const InputDecoration(labelText: 'Identificación'),
      onChanged: (v) => _refresh(() => _zones[_selected]['label'] = v),
    ),
    const SizedBox(height: 8),
    TextFormField(
      key: ValueKey('zone-name-$_selected'), initialValue: '${_zones[_selected]['name']}',
      decoration: const InputDecoration(labelText: 'Nombre de la zona o contenedor'),
      onChanged: (v) => _zones[_selected]['name'] = v,
    ),
    const SizedBox(height: 16),
    const Text('Dimensiones del contenedor (opcionales)'), const SizedBox(height: 8), _dimensions(),
    const SizedBox(height: 8),
    const Text('Medidas reales · plano orientativo', style: TextStyle(fontSize: 12)),
    const SizedBox(height: 16),
    TextFormField(
      key: ValueKey('zone-target-$_selected'), initialValue: '${_zones[_selected]['target'] ?? ''}',
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(labelText: 'Máximo de paquetes en esta zona'),
      onChanged: (v) => _zones[_selected]['target'] = int.tryParse(v),
    ),
    const SizedBox(height: 12), const Text('Color de la zona'), _colors(), _customColorButton(),
  ]);

  Widget _saveActions() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    if (_error != null) Semantics(liveRegion: true, child: Text(_error!,
      style: TextStyle(color: Theme.of(context).colorScheme.error))),
    FilledButton.icon(
      key: const Key('save-vehicle-layout'), onPressed: _busy || _zones.isEmpty ? null : _save,
      icon: Icon(_busy ? Icons.hourglass_top : Icons.check),
      label: Text(_busy ? 'Guardando…' : 'Guardar distribución', textAlign: TextAlign.center),
    ),
    TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Cancelar edición')),
  ]);

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      key: const Key('vehicle-editor'),
      appBar: AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context), actions: [const RiderBizMoreMenu()], title: RiderBizHeaderLogo(backgroundColor: Theme.of(context).scaffoldBackgroundColor)),
      body: AbsorbPointer(absorbing: _busy, child: SingleChildScrollView(
        key: const Key('vehicle-editor-scroll'), padding: EdgeInsets.fromLTRB(12, 12, 12, RiderBizActionSpacing.bottom(context, fallback: 12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_editing ? 'Personalizar zona' : 'Distribución de la furgoneta',
            style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 8),
          if (!_editing) ...[
            workHeading('Tu plano de carga'), Text(_reference.name), const SizedBox(height: 12),
            FilledButton.icon(key: const Key('customize-vehicle-layout'), onPressed: _edit,
              icon: const Icon(Icons.inventory_2_outlined), label: const Text('Personalizar zona')),
            const SizedBox(height: 8),
            OutlinedButton.icon(key: const Key('view-personalize-space'), onPressed: _openCanvas,
              icon: const Icon(Icons.dashboard_customize_outlined), label: const Text('Personalizar espacio')),
            SizedBox(height: 390, child: _preview()),
            workNote('Cabina arriba · acceso trasero abajo. Plano orientativo: comprueba las medidas de tu vehículo.'),
            if (_zones.isEmpty) workNote('Ejemplo visual de cuatro zonas. Pulsa Personalizar zona para crear la tuya.'),
            if (widget.showLoad) ..._loadCards(),
          ] else ...[
            OutlinedButton.icon(key: const Key('zone-to-space'), onPressed: _busy ? null : _openCanvas,
              icon: const Icon(Icons.dashboard_customize_outlined), label: const Text('Personalizar espacio')),
            const SizedBox(height: 8), _zonePicker(),
            const SizedBox(height: 12),
            if (_zones.isEmpty) const Text('Agrega una zona o contenedor para empezar.') else _zoneFields(),
            OutlinedButton.icon(key: const Key('add-vehicle-zone'), onPressed: _addZone,
              icon: const Icon(Icons.add), label: const Text('Agregar zona')),
            if (_zones.isNotEmpty) ...[
              const SizedBox(height: 8),
              FilledButton.tonalIcon(key: const Key('zone-areas-map'), onPressed: _busy ? null : _pickOnMap,
                icon: const Icon(Icons.map_outlined),
                label: Text('Elegir en el mapa las localidades de ${_zones[_selected]['label']}')),
            ],
            if (_zones.isNotEmpty) ExpansionTile(key: ValueKey('zone-areas-$_selected'),
              title: const Text('Áreas de reparto asociadas'), children: [_areaSettings()]),
            ExpansionTile(key: ValueKey('zone-information-$_selected'), title: const Text('Información de distribución'), children: [
              const Padding(padding: EdgeInsets.all(12), child: Text(
                'Recomendación inicial: 20 paquetes por zona. Ajusta el máximo según el tamaño de los paquetes y la capacidad real del contenedor, y mantén un pasillo de acceso.',
              )),
            ]),
            const SizedBox(height: 12), _saveActions(),
          ],
        ]),
      )),
    ),
  );
}

