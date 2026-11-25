import '../../theme/riderbiz_more_menu.dart';
import 'package:riderbiz_mobile/theme/riderbiz_gradient_surfaces.dart';
import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import '../../theme/riderbiz_action_spacing.dart';

import '../../data/local/capture_assignment_database.dart';
import '../postal/postal_resolver.dart';
import 'capture_assignment_store.dart';

class CaptureZonesScreen extends StatefulWidget {
  const CaptureZonesScreen({super.key, required this.store});
  final CaptureAssignmentStore store;
  @override
  State<CaptureZonesScreen> createState() => _CaptureZonesScreenState();
}

class _CaptureZonesScreenState extends State<CaptureZonesScreen> {
  late Future<List<CaptureZoneDefinition>> _loading;
  @override
  void initState() {
    super.initState();
    _loading = widget.store.zones();
  }

  void _reloadZones() {
    final next = widget.store.zones();
    setState(() {
      _loading = next;
    });
  }

  Future<void> _edit([CaptureZoneDefinition? zone]) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _ZoneEditor(store: widget.store, initial: zone),
      ),
    );
    if (mounted) _reloadZones();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context), title: const Text('Zonas de carga')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _edit,
      icon: const Icon(Icons.add),
      label: const Text('Crear zona'),
    ),
    body: FutureBuilder<List<CaptureZoneDefinition>>(
      future: _loading,
      builder: (context, s) {
        if (s.hasError) {
          return Center(
            child: TextButton(
              onPressed: _reloadZones,
              child: const Text('No se pudieron cargar las zonas. Reintentar'),
            ),
          );
        }
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final zones = s.data!;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            const Text(
              'Relaciona cada zona de tu vehículo con sus códigos postales y localidades. La asignación se hará después de confirmar la lectura.',
            ),
            const SizedBox(height: 16),
            if (zones.isEmpty) const Text('Todavía no hay zonas configuradas.'),
            for (final zone in zones)
              RiderBizGradientCard(
                child: ListTile(
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: Text('Zona ${zone.zone.name}'),
                  subtitle: Text(
                    zone.placeKeys.isEmpty
                        ? 'Sin localidades · no asigna paquetes'
                        : '${zone.placeKeys.length} combinaciones de CP y localidad',
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => _edit(zone),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _ZoneEditor extends StatefulWidget {
  const _ZoneEditor({required this.store, this.initial});
  final CaptureAssignmentStore store;
  final CaptureZoneDefinition? initial;
  @override
  State<_ZoneEditor> createState() => _ZoneEditorState();
}

class _ZoneEditorState extends State<_ZoneEditor> {
  late final TextEditingController _name;
  late final List<PostalPlace> _places;
  late final Set<String> _selected;
  String _query = '';
  String? _error;
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initial?.zone.name ?? '');
    _selected = {...?widget.initial?.placeKeys};
    _places = widget.store.catalog.places.toList()
      ..sort(
        (a, b) => '${a.postalCode} ${a.locality}'.compareTo(
          '${b.postalCode} ${b.locality}',
        ),
      );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.store.saveZone(
        id: widget.initial?.zone.id,
        name: _name.text,
        placeKeys: _selected,
      );
      if (mounted) Navigator.of(context).pop();
    } on CaptureAssignmentException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'No se pudo guardar la zona. Tu selección se conserva.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = normalizePostalName(_query);
    final shown = _places
        .where(
          (p) =>
              q.isEmpty ||
              normalizePostalName(
                '${p.postalCode} ${p.locality} ${p.municipality}',
              ).contains(q),
        )
        .toList();
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context),
          title: Text(widget.initial == null ? 'Crear zona' : 'Editar zona'),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _name,
                    enabled: !_saving,
                    maxLength: 24,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Nombre de zona',
                      hintText: 'Por ejemplo: A, B o 1',
                    ),
                  ),
                  TextField(
                    enabled: !_saving,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                      labelText: 'Buscar CP o localidad',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_selected.length} seleccionadas. Cada combinación solo puede pertenecer a una zona.',
                  ),
                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: shown.length,
                itemBuilder: (context, i) {
                  final p = shown[i], key = capturePlaceKey(shown[i]);
                  return CheckboxListTile(
                    value: _selected.contains(key),
                    title: Text('${p.postalCode} · ${p.locality}'),
                    subtitle: Text(p.municipality),
                    onChanged: _saving
                        ? null
                        : (v) => setState(() {
                            if (v == true) {
                              _selected.add(key);
                            } else {
                              _selected.remove(key);
                            }
                          }),
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              bottom: RiderBizActionSpacing.safeAreaBottom(context),
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, RiderBizActionSpacing.bottom(context, fallback: 16)),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Guardando…' : 'Guardar zona'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CaptureParcelsScreen extends StatefulWidget {
  const CaptureParcelsScreen({
    super.key,
    required this.store,
    required this.loadId,
  });
  final CaptureAssignmentStore store;
  final String loadId;
  @override
  State<CaptureParcelsScreen> createState() => _CaptureParcelsScreenState();
}

class _CaptureParcelsScreenState extends State<CaptureParcelsScreen> {
  late Future<List<CaptureParcel>> _loading;
  @override
  void initState() {
    super.initState();
    _loading = widget.store.parcels(widget.loadId);
  }

  void _reloadParcels() {
    final next = widget.store.parcels(widget.loadId);
    setState(() {
      _loading = next;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context), title: const Text('Paquetes asignados')),
    body: FutureBuilder<List<CaptureParcel>>(
      future: _loading,
      builder: (context, s) {
        if (s.hasError) {
          return Center(
            child: TextButton(
              onPressed: _reloadParcels,
              child: const Text(
                'No se pudieron cargar los paquetes. Reintentar',
              ),
            ),
          );
        }
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final parcels = s.data!;
        final totals = <String, int>{};
        for (final p in parcels) {
          totals.update(p.zoneName, (v) => v + 1, ifAbsent: () => 1);
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '${parcels.length} paquetes en esta carga',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final e in totals.entries)
                  Chip(label: Text('Zona ${e.key}: ${e.value}')),
              ],
            ),
            if (parcels.isEmpty)
              const Text('Todavía no hay paquetes asignados.'),
            for (final p in parcels)
              RiderBizGradientCard(
                child: ListTile(
                  title: Text('Zona ${p.zoneName}'),
                  subtitle: Text(
                    '${p.street}\n${p.postalCode} ${p.locality}\nMarca visible: ${p.visibleBrandName}',
                  ),
                  isThreeLine: true,
                ),
              ),
          ],
        );
      },
    ),
  );
}
