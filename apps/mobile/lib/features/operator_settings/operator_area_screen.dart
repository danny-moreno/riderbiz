import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/local/capture_assignment_database.dart';
import '../../theme/riderbiz_action_spacing.dart';
import '../../theme/riderbiz_header.dart';
import '../capture_assignment/capture_assignment_store.dart';
import '../postal/postal_navarra_catalog.dart';
import '../postal/postal_resolver.dart';
import '../workspace/workspace_components.dart';
import 'zone_map_picker.dart';

/// «Zona de reparto» of an operator (Danny, 27/11/2026): the localities where
/// the rider delivers for it. It comes filled with the usual area (every
/// locality of the load zones); a new locality without a load zone is given
/// one here, so its packages can always be saved.
class OperatorAreaScreen extends StatefulWidget {
  const OperatorAreaScreen({required this.operatorName, this.store, super.key});
  final String operatorName;
  final CaptureAssignmentStore? store;

  @override
  State<OperatorAreaScreen> createState() => _OperatorAreaScreenState();
}

class _OperatorAreaScreenState extends State<OperatorAreaScreen> {
  late final CaptureAssignmentStore _store;
  late final bool _ownsStore;
  final _cp = TextEditingController();
  Set<String> _selected = {};
  List<CaptureZoneDefinition> _zones = const [];
  final Map<String, String> _newZoneFor = {}; // place key -> load zone id
  bool _loading = true, _saving = false;
  ZoneMapData? _map;
  String? _error, _lastTap;

  PostalCatalog get _catalog => _store.catalog;

  @override
  void initState() {
    super.initState();
    _ownsStore = widget.store == null;
    _store = widget.store ??
        CaptureAssignmentStore(database: CaptureAssignmentDatabase(), catalog: riderbizNavarraPostalCatalog);
    _load();
  }

  Future<void> _load() async {
    final area = await _store.operatorArea(widget.operatorName);
    final zones = await _store.zones();
    ZoneMapData? map;
    try {
      map = (await ZoneMapData.load()).resolve(_catalog, capturePlaceKey);
    } catch (_) {
      map = null; // the postcode list still works
    }
    if (!mounted) return;
    setState(() {
      _selected = {...area};
      _zones = zones;
      _map = map;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _cp.dispose();
    if (_ownsStore) _store.database.close();
    super.dispose();
  }

  late final Map<String, PostalPlace> _placeByKey = {for (final p in _catalog.places) capturePlaceKey(p): p};
  PostalPlace? _place(String key) => _placeByKey[key];

  bool _hasLoadZone(String key) => _zones.any((z) => z.placeKeys.contains(key));

  void _addPostcode() {
    final code = _cp.text.trim();
    final places = RegExp(r'^\d{5}$').hasMatch(code) ? _catalog.lookup('ES', code) : const <PostalPlace>[];
    _update(() {
      if (places.isEmpty) {
        _error = 'No encuentro ese código postal.';
        return;
      }
      _error = null;
      _selected.addAll(places.map(capturePlaceKey));
      _cp.clear();
    });
  }

  /// A tap on the map marks the localities of the area (a municipality, or
  /// a postcode area of it when zoomed in), or unmarks them
  /// when they were all marked (30/11/2026: only the area's own localities,
  /// not those of the neighbours that share its postcode).
  void _toggleArea(ZoneArea area) {
    final keys = area.placeKeys;
    if (keys.isEmpty) {
      setState(() => _lastTap = '${area.cps.join(', ')} ${area.name.split(RegExp(r'\s*/\s*')).first}: '
          'sin localidades en el catálogo postal. Añádela por código postal en «Localidades».');
      return;
    }
    setState(() {
      final municipality = area.name.split(RegExp(r'\s*/\s*')).first;
      // 03/12/2026: the line names what was marked (postcode, its towns or
      // neighbourhoods and the municipality), so the rider checks it on the
      // map without opening the list.
      final caption = area.caption?.split('\n');
      final name = caption == null
          ? municipality
          : [caption.first, if (caption.length > 1 && caption[1].isNotEmpty) caption[1], municipality].join(' · ');
      if (_selected.containsAll(keys)) {
        _selected.removeAll(keys);
        for (final k in keys) {
          _newZoneFor.remove(k);
        }
        _lastTap = '$name: desmarcado.';
      } else {
        _selected.addAll(keys);
        _lastTap = '$name: marcado (${keys.length} ${keys.length == 1 ? 'localidad' : 'localidades'}).';
      }
      _error = null;
    });
  }

  Future<void> _confirm() async {
    final missing = _selected.where((k) => !_hasLoadZone(k) && _newZoneFor[k] == null).toList();
    if (_selected.isEmpty) {
      setState(() => _error = 'Elige al menos una localidad.');
      return;
    }
    if (missing.isNotEmpty) {
      _update(() => _error = 'Asigna una zona de carga a las localidades nuevas.');
      if (_map != null && _sheetRefresh == null) unawaited(_openDetails());
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // New localities first join their load zone, then the area is saved.
      for (final zone in _zones) {
        final added = _newZoneFor.entries.where((e) => e.value == zone.zone.id).map((e) => e.key).toSet();
        if (added.isEmpty) continue;
        await _store.saveZone(id: zone.zone.id, name: zone.zone.name, placeKeys: {...zone.placeKeys, ...added});
      }
      await _store.saveOperatorArea(widget.operatorName, _selected);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'No se pudo guardar la zona de reparto. Inténtalo de nuevo.';
      });
    }
  }

  StateSetter? _sheetRefresh;

  /// Changes seen at once on the screen and in the open «Localidades» window.
  void _update(VoidCallback change) {
    setState(change);
    _sheetRefresh?.call(() {});
  }

  int get _pendingZones => _selected.where((k) => !_hasLoadZone(k) && _newZoneFor[k] == null).length;

  /// The rest of the flow in a window over the map (Danny, 30/11/2026): the
  /// map keeps the whole screen to work on.
  Future<void> _openDetails() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(builder: (context, refresh) {
        _sheetRefresh = refresh;
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: .75,
            minChildSize: .4,
            maxChildSize: .95,
            builder: (context, scroll) => ListView(
              key: const ValueKey('area-details-list'),
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              children: [
                Text('Localidades de ${widget.operatorName}', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                ..._details(context),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => Navigator.pop(sheet),
                  child: const Text('Volver al mapa'),
                ),
              ],
            ),
          ),
        );
      }),
    );
    _sheetRefresh = null;
  }

  List<Widget> _details(BuildContext context) {
    final places = _selected.map((k) => (key: k, place: _place(k))).where((e) => e.place != null).toList()
      ..sort((a, b) => '${a.place!.postalCode}${a.place!.locality}'.compareTo('${b.place!.postalCode}${b.place!.locality}'));
    return [
      WorkPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        workNote('Localidades donde repartes para este operador. Viene con tu zona habitual: '
            'si es la misma, confirma. El lector descarta direcciones de fuera de esta zona '
            '(por ejemplo, la del remitente) y te avisa si no encuentra otra.'),
        if (_map != null) ...[
          const SizedBox(height: 6),
          workNote('Al acercar el mapa, cada zona es un código postal oficial de un municipio (IDENA). '
              'Las localidades y barrios que comparten código se marcan juntos: si no repartes alguna, '
              'quítala en esta lista.'),
        ],
      ])),
      const SizedBox(height: 12),
      for (final e in places)
        CheckboxListTile(
          key: ValueKey('area-${e.key}'),
          value: true,
          title: Text('${e.place!.postalCode} ${e.place!.locality}'),
          subtitle: _hasLoadZone(e.key)
              ? null
              : DropdownButton<String>(
                  key: ValueKey('area-zone-${e.key}'),
                  hint: const Text('Elige su zona de carga'),
                  value: _newZoneFor[e.key],
                  items: [
                    for (final z in _zones)
                      DropdownMenuItem(value: z.zone.id, child: Text('Zona ${z.zone.name}')),
                  ],
                  onChanged: _saving ? null : (v) => _update(() => _newZoneFor[e.key] = v!),
                ),
          onChanged: _saving ? null : (_) => _update(() {
            _selected.remove(e.key);
            _newZoneFor.remove(e.key);
          }),
        ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: TextField(
          key: const ValueKey('area-postcode'),
          controller: _cp,
          keyboardType: TextInputType.number,
          maxLength: 5,
          decoration: const InputDecoration(labelText: 'Añadir localidad por código postal', counterText: ''),
          onSubmitted: (_) => _addPostcode(),
        )),
        const SizedBox(width: 8),
        OutlinedButton(key: const ValueKey('area-add'), onPressed: _saving ? null : _addPostcode,
            child: const Text('Añadir')),
      ]),
      if (_error != null) Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ),
      if (_map != null) ...[
        const SizedBox(height: 16),
        for (final line in _map!.attribution)
          Text(line, style: Theme.of(context).textTheme.bodySmall),
      ],
    ];
  }

  Widget _confirmButton() => FilledButton(
        key: const ValueKey('area-confirm'),
        onPressed: _saving ? null : _confirm,
        child: const Text('Confirmar'),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottom = RiderBizActionSpacing.bottom(context, fallback: 12);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: RiderBizHeader.toolbarHeight(context),
        title: const Text('Zona de reparto'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _map == null
              // Without the map, the list is the whole screen.
              ? ListView(
                  padding: EdgeInsets.fromLTRB(20, 20, 20, bottom),
                  children: [
                    Text(widget.operatorName, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 6),
                    ..._details(context),
                    const SizedBox(height: 20),
                    _confirmButton(),
                  ],
                )
              // The map takes the screen (Danny, 30/11/2026); the list, the
              // postcode and the load zones open in a window.
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: '${widget.operatorName} · ', style: theme.textTheme.titleSmall),
                      TextSpan(text: _lastTap ?? 'Toca un municipio. Acerca para elegir por código postal.',
                          style: theme.textTheme.bodyMedium),
                    ]), key: const ValueKey('area-last-tap'), maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
                  Expanded(child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: ZoneMapPicker(
                      data: _map!,
                      selectedKeys: {..._selected},
                      onToggle: _saving ? (_) {} : _toggleArea,
                    ),
                  )),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                    child: Text('Mapa: Gobierno de Navarra (IDENA) y Ayuntamiento de Pamplona, CC BY 4.0, modificado. '
                        'Detalle en «Localidades».',
                        style: theme.textTheme.bodySmall, maxLines: 2),
                  ),
                  if (_error != null) Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: Text(_error!, key: const ValueKey('area-error'),
                        style: TextStyle(color: theme.colorScheme.error)),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, bottom),
                    child: Row(children: [
                      Expanded(child: OutlinedButton.icon(
                        key: const ValueKey('area-details'),
                        onPressed: _openDetails,
                        icon: Icon(_pendingZones > 0 ? Icons.warning_amber_rounded : Icons.list_alt),
                        label: Text(_pendingZones > 0
                            ? 'Localidades (${_selected.length}) · $_pendingZones sin zona'
                            : 'Localidades (${_selected.length})',
                            maxLines: 2, textAlign: TextAlign.center),
                      )),
                      const SizedBox(width: 8),
                      Expanded(child: _confirmButton()),
                    ]),
                  ),
                ]),
    );
  }
}
