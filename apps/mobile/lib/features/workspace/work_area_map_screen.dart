import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../theme/riderbiz_action_spacing.dart';
import '../../theme/riderbiz_header.dart';
import '../capture_assignment/capture_assignment_store.dart';
import '../operator_settings/zone_map_picker.dart';
import '../postal/postal_navarra_catalog.dart';
import 'workspace_components.dart';

/// What the map returns to «Personalizar zona»: the area ids of the zone and
/// the work areas (municipalities) it needs.
typedef WorkAreaMapResult = ({List<String> areaIds, List<Map<String, dynamic>> areas});

/// A work area of the territory catalogue for a municipality of the map,
/// with the same shape as the ones chosen in the onboarding.
Map<String, dynamic> workAreaForMunicipality(String ineCode, String name, List<String> cps) => {
      'id': 'municipality:$ineCode',
      'name': name,
      'kind': 'municipality',
      'cps': cps,
      'municipalityId': ineCode,
      'municipality': name,
      'province': ineCode.substring(0, 2),
      'country': 'ES',
      'relationStatus': 'pending',
      'automaticAssignmentAllowed': false,
    };

/// A postcode area of a municipality (the map zoomed in): its own
/// localities go with it, so a load zone takes only that part.
Map<String, dynamic> workAreaForPostcode(ZoneArea part) => {
      'id': postcodeAreaId(part),
      'name': postcodeAreaName(part),
      'kind': 'postcodeArea',
      'cps': part.cps,
      'municipalityId': part.ineCode,
      'municipality': part.name,
      'province': part.ineCode!.substring(0, 2),
      'country': 'ES',
      'relationStatus': 'pending',
      'automaticAssignmentAllowed': false,
      'placeKeys': part.placeKeys.toList()..sort(),
    };

/// «postcode:31008:31201»: the postcode area of a municipality.
String postcodeAreaId(ZoneArea part) => 'postcode:${part.cps.first}:${part.ineCode}';

/// «31008 · Ermitagaña-Mendebaldea · San Juan · Pamplona».
String postcodeAreaName(ZoneArea part) {
  final lines = part.caption?.split('\n') ?? [part.cps.first];
  final municipality = part.name.split(RegExp(r'\s*/\s*')).first;
  return [lines.first, if (lines.length > 1 && lines[1].isNotEmpty) lines[1], municipality].join(' · ');
}

/// «Elegir en el mapa» of a load zone (Danny, 30/11/2026): tap the
/// municipalities that go in this zone. A municipality already in another
/// zone is shown in grey and is not taken, so no locality ends up in two
/// zones.
///
/// 05/12/2026 (Danny: the two ways must have the same selection map): it is
/// the map of «Zona de reparto». Zoomed in, each postcode area of a
/// municipality is taken on its own (the Pamplona postcodes with their
/// neighbourhoods); zoomed out, the whole municipality.
class WorkAreaMapScreen extends StatefulWidget {
  const WorkAreaMapScreen({
    required this.zoneLabel,
    required this.areaIds,
    required this.takenBy,
    super.key,
  });
  final String zoneLabel;
  /// Area ids of this zone; those that are not municipalities are kept.
  final List<String> areaIds;
  /// Area id -> label of the other zone that has it.
  final Map<String, String> takenBy;

  @override
  State<WorkAreaMapScreen> createState() => _WorkAreaMapScreenState();
}

class _WorkAreaMapScreenState extends State<WorkAreaMapScreen> {
  ZoneMapData? _map;
  Map<String, List<dynamic>> _territory = const {};
  late final List<String> _ids = List.of(widget.areaIds);
  String? _message;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final map = (await ZoneMapData.load()).resolve(riderbizNavarraPostalCatalog, capturePlaceKey);
      final doc = jsonDecode(await rootBundle.loadString('assets/data/territory.json')) as Map<String, dynamic>;
      final territory = {
        for (final r in (doc['municipalities'] as List).cast<List<dynamic>>())
          if ((r[0] as String).startsWith('31')) r[0] as String: r,
      };
      if (!mounted) return;
      setState(() {
        _map = map;
        _territory = territory;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  String _idOf(ZoneArea a) => 'municipality:${a.ineCode}';

  bool _isPart(ZoneArea a) => a.caption != null;

  List<ZoneArea> _partsOf(ZoneArea municipality) =>
      [for (final p in _map!.postcodes) if (p.id == municipality.id) p];

  Set<String> _keysOf(Iterable<String> ids) => {
        for (final m in _map!.municipalities)
          if (m.ineCode != null && ids.contains(_idOf(m))) ...m.placeKeys,
        for (final p in _map!.postcodes)
          if (p.ineCode != null && ids.contains(postcodeAreaId(p))) ...p.placeKeys,
      };

  /// The other zone that has this area, or part of it, or the municipality it is in.
  String? _takenBy(ZoneArea area) {
    if (_isPart(area)) {
      return widget.takenBy[postcodeAreaId(area)] ??
          widget.takenBy['municipality:${area.ineCode}'];
    }
    return widget.takenBy[_idOf(area)] ??
        [for (final p in _partsOf(area)) widget.takenBy[postcodeAreaId(p)]].nonNulls.firstOrNull;
  }

  void _toggle(ZoneArea area) {
    if (area.ineCode == null) return;
    final part = _isPart(area);
    final name = part ? postcodeAreaName(area) : area.name.split(RegExp(r'\s*/\s*')).first;
    final municipalityId = 'municipality:${area.ineCode}';
    setState(() {
      final other = _takenBy(area);
      if (other != null) {
        _message = part || widget.takenBy[municipalityId] != null
            ? '$name ya está en la zona $other. Quítalo allí para moverlo aquí.'
            : 'Parte de $name ya está en la zona $other. Acerca el mapa y elige sus códigos postales.';
        return;
      }
      if (!part) {
        final partIds = [for (final p in _partsOf(area)) postcodeAreaId(p)];
        if (_ids.remove(_idOf(area))) {
          _message = '$name: fuera de la zona ${widget.zoneLabel}.';
        } else {
          // The whole municipality replaces its postcode areas.
          _ids
            ..removeWhere(partIds.contains)
            ..add(_idOf(area));
          _message = '$name: en la zona ${widget.zoneLabel}.';
        }
        return;
      }
      final id = postcodeAreaId(area);
      if (_ids.remove(id)) {
        _message = '$name: fuera de la zona ${widget.zoneLabel}.';
      } else if (_ids.contains(municipalityId)) {
        // Taking one postcode out of a whole municipality leaves the others.
        final municipality = _map!.municipalities.firstWhere((m) => m.id == area.id);
        _ids
          ..remove(municipalityId)
          ..addAll([for (final p in _partsOf(municipality)) if (!identical(p, area)) postcodeAreaId(p)]);
        _message = '$name: fuera de la zona ${widget.zoneLabel}.';
      } else {
        _ids.add(id);
        _message = '$name: en la zona ${widget.zoneLabel}.';
      }
    });
  }

  void _confirm() {
    final parts = {for (final p in _map!.postcodes) if (p.ineCode != null) postcodeAreaId(p): p};
    final areas = <Map<String, dynamic>>[
      for (final id in _ids)
        if (id.startsWith('municipality:') && _territory[id.substring(13)] != null)
          workAreaForMunicipality(id.substring(13), _territory[id.substring(13)]![1] as String,
              List<String>.from(_territory[id.substring(13)]![2] as List))
        else if (parts[id] != null)
          workAreaForPostcode(parts[id]!),
    ];
    Navigator.pop<WorkAreaMapResult>(context, (areaIds: List.of(_ids), areas: areas));
  }

  @override
  Widget build(BuildContext context) {
    final map = _map;
    final count = _ids.where((id) => id.startsWith('municipality:') || id.startsWith('postcode:')).length;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: RiderBizHeader.toolbarHeight(context),
        title: Text('Zona ${widget.zoneLabel} en el mapa'),
      ),
      body: _failed
          ? const Center(child: Text('No se pudo abrir el mapa. Usa la lista de áreas.'))
          : map == null
              ? const Center(child: CircularProgressIndicator())
              : Padding(
                  padding: EdgeInsets.fromLTRB(8, 8, 8, RiderBizActionSpacing.bottom(context, fallback: 12)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    workNote('Toca los municipios que cargas en esta zona. Acerca para elegir por código postal. '
                        'En gris, lo que ya está en otra zona.'),
                    const SizedBox(height: 8),
                    Expanded(child: ZoneMapPicker(
                      key: const ValueKey('work-area-map'),
                      data: map,
                      selectedKeys: _keysOf(_ids),
                      takenKeys: _keysOf(widget.takenBy.keys),
                      onToggle: _toggle,
                    )),
                    const SizedBox(height: 6),
                    Text(_message ?? '$count ${count == 1 ? 'área' : 'áreas'} en esta zona.',
                        key: const ValueKey('work-area-map-message'),
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 6),
                    // Short credit: the map keeps the space (full text in «Zona de reparto»).
                    Text('Mapa: Gobierno de Navarra (IDENA) y Ayuntamiento de Pamplona, CC BY 4.0, modificado.',
                        style: Theme.of(context).textTheme.bodySmall, maxLines: 2),
                    const SizedBox(height: 12),
                    FilledButton(
                      key: const ValueKey('work-area-map-confirm'),
                      onPressed: _confirm,
                      child: const Text('Usar estas áreas'),
                    ),
                  ]),
                ),
    );
  }
}
