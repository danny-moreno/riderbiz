import 'dart:async';

import 'package:flutter/material.dart';

import '../capture_assignment/load_zone_sync.dart';
import '../postal/postal_navarra_catalog.dart';
import '../route_optimization/load_advice.dart';
import 'workspace_store.dart';

/// Carga recomendada (diseño aprobado por Danny el 05-12-2026, claro y
/// oscuro): the notice at the close of the workday and the screen that
/// compares the van as it is with the recommended load. The saving is
/// highlighted in both. Nothing is applied without the rider.

String loadSavingText(LoadAdvice advice) =>
    'unos ${(advice.saving.inSeconds / 60).round()} min al día';

/// The highlighted saving: soft fill with the contour colour.
class LoadSavingBox extends StatelessWidget {
  const LoadSavingBox({required this.title, required this.detail, super.key});
  final String title, detail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      key: const Key('load-advice-saving'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        border: Border.all(color: scheme.outline, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 3),
            child: Icon(Icons.timer_outlined, size: 22, color: scheme.onSurface)),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 2),
        Text(detail, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
      ]),
    );
  }
}

/// In the close summary: «Para mañana: tu carga se puede organizar mejor».
class LoadAdviceCard extends StatelessWidget {
  const LoadAdviceCard({required this.advice, required this.onView, required this.onKeep, super.key});
  final LoadAdvice advice;
  final VoidCallback onView, onKeep;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: const Key('load-advice-card'),
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant)),
      child: Padding(padding: const EdgeInsets.all(14), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Para mañana: tu carga se puede organizar mejor',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          LoadSavingBox(title: 'Ahorrarías ${loadSavingText(advice)}',
            detail: 'Según el orden de reparto desde donde cargas'),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: TextButton(key: const Key('load-advice-keep'), onPressed: onKeep,
              child: const Text('Mantener actual', textAlign: TextAlign.center))),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: FilledButton(key: const Key('load-advice-view'), onPressed: onView,
              child: const Text('Ver recomendación', textAlign: TextAlign.center))),
          ]),
        ])),
    );
  }
}

/// Actual against recommended, with the reason and the two actions.
class LoadAdviceScreen extends StatelessWidget {
  const LoadAdviceScreen({required this.advice, required this.zones, required this.areaNames,
    required this.onApply, required this.onKeep, super.key});
  final LoadAdvice advice;
  final List<Map<String, dynamic>> zones;
  final Map<String, String> areaNames;
  final Future<void> Function() onApply, onKeep;

  String _names(List ids) {
    final names = [for (final id in ids) areaNames['$id'] ?? '$id'];
    return names.isEmpty ? '—' : names.join(', ');
  }

  String _areasOf(String label) {
    for (final z in zones) {
      if ('${z['label']}'.trim().toUpperCase() == label) return _names(z['areaIds'] as List? ?? const []);
    }
    return label;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final minutes = (advice.saving.inSeconds / 60).round();
    final recommended = advice.apply(zones);
    return Scaffold(
      key: const Key('load-advice-screen'),
      appBar: AppBar(title: const Text('Carga recomendada')),
      body: SafeArea(child: Column(children: [
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
          LoadSavingBox(title: 'Ahorras ${loadSavingText(advice)}',
            detail: 'Calculado desde donde has cargado y con tus paradas de hoy'),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _VanPlan(title: 'Actual', zones: zones, names: _names, moved: const [])),
            const SizedBox(width: 10),
            Expanded(child: _VanPlan(title: 'Recomendada', zones: recommended, names: _names,
              moved: advice.moved, key: const Key('load-advice-recommended'))),
          ]),
          const SizedBox(height: 12),
          Text('• ${_areasOf(advice.first)} se reparte primero: junto a la puerta.', style: text.bodyMedium),
          const SizedBox(height: 3),
          Text('• ${_areasOf(advice.last)} se reparte al final: al fondo.', style: text.bodyMedium),
          const SizedBox(height: 8),
          Text('Solo se intercambian las áreas de ${advice.moved.length} zonas: cada zona conserva su '
              'nombre, color y sitio en la furgoneta; puedes deshacerlo en Personalizar zonas.',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        ])),
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FilledButton(key: const Key('load-advice-apply'),
              onPressed: () async {
                await onApply();
                if (context.mounted) Navigator.of(context).pop(true);
              },
              child: Text('Aplicar recomendación · −$minutes min')),
            TextButton(key: const Key('load-advice-screen-keep'),
              onPressed: () async {
                await onKeep();
                if (context.mounted) Navigator.of(context).pop(false);
              },
              child: const Text('Mantener actual')),
          ])),
      ])),
    );
  }
}

/// The van seen from above: cab at the top, doors at the bottom, each zone
/// where the rider drew it.
class _VanPlan extends StatelessWidget {
  const _VanPlan({required this.title, required this.zones, required this.names,
    required this.moved, super.key});
  final String title;
  final List<Map<String, dynamic>> zones;
  final String Function(List ids) names;
  final List<String> moved;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Column(children: [
      Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      AspectRatio(aspectRatio: .72, child: Container(
        decoration: BoxDecoration(border: Border.all(color: scheme.outline, width: 2),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26), bottom: Radius.circular(8))),
        child: Column(children: [
          Padding(padding: const EdgeInsets.only(top: 4),
            child: Text('Cabina', style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant))),
          Expanded(child: Padding(padding: const EdgeInsets.all(6), child: LayoutBuilder(
            builder: (context, box) => Stack(children: [
              for (final z in zones)
                if (z['x'] is num && z['y'] is num && z['w'] is num && z['h'] is num)
                  Positioned(
                    left: (z['x'] as num) * box.maxWidth,
                    top: (z['y'] as num) * box.maxHeight,
                    width: (z['w'] as num) * box.maxWidth,
                    height: (z['h'] as num) * box.maxHeight,
                    child: Padding(padding: const EdgeInsets.all(1.5), child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        border: Border.all(
                          color: moved.contains('${z['label']}'.trim().toUpperCase())
                              ? scheme.outline : scheme.outlineVariant,
                          width: moved.contains('${z['label']}'.trim().toUpperCase()) ? 2 : 1),
                        borderRadius: BorderRadius.circular(6)),
                      child: Text.rich(TextSpan(children: [
                        TextSpan(text: '${z['label']} ', style: const TextStyle(fontWeight: FontWeight.w700)),
                        TextSpan(text: names(z['areaIds'] as List? ?? const [])),
                      ]), style: text.labelSmall, overflow: TextOverflow.fade),
                    )),
                  ),
            ]),
          ))),
        ]),
      )),
      const SizedBox(height: 3),
      Text('Puertas', style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
    ]);
  }
}

/// The advice to show when the workday closes, or null.
LoadAdvice? loadAdviceAtClose(WorkspaceStore store, {DateTime? now}) => LoadAdvice.toShow(
  store.setup['loadAdvice'], store.zones, now ?? DateTime.now(),
  points: store.setup['loadPoints'] as List? ?? const [], kept: store.setup['loadAdviceKept']);

/// Area id → name, for the van drawings.
Map<String, String> loadAreaNames(WorkspaceStore store) => {
  for (final a in (store.setup['areas'] as List? ?? const []))
    if (a is Map) '${a['id']}': '${a['name'] ?? a['id']}',
};

/// «Aplicar recomendación»: the zones keep labels, colours and drawing; the
/// areas move, and the reader learns where each locality goes now.
Future<void> applyLoadAdviceToVan(WorkspaceStore store, LoadAdvice advice,
    {Future<int> Function(List<LoadZoneChange>) sync = syncLoadZones}) async {
  final before = {
    for (final z in store.zones)
      '${z['label']}'.trim().toUpperCase(): [for (final id in (z['areaIds'] as List? ?? const [])) '$id'],
  };
  await store.applyLoadAdvice(advice);
  final byId = {
    for (final a in (store.setup['areas'] as List? ?? const []))
      if (a is Map) '${a['id']}': a,
  };
  Set<String> keys(Iterable<String> ids) => {
    for (final id in ids)
      if (byId[id] != null) ...captureKeysForArea(riderbizNavarraPostalCatalog, byId[id]!),
  };
  final changes = <LoadZoneChange>[
    for (final label in advice.moved)
      (label: label, keys: keys(advice.areas[label] ?? const []),
        dropped: keys(before[label] ?? const []).difference(keys(advice.areas[label] ?? const []))),
  ];
  debugPrint('REAL_FLOW stage=load_advice action=apply zones=${advice.moved.length}');
  unawaited(sync(changes).then((_) {}, onError: (_) {
    debugPrint('REAL_FLOW stage=load_zone_sync result=error');
  }));
}

/// The card wired to the store: opens the screen or keeps the load.
Widget loadAdviceNotice(BuildContext context, WorkspaceStore store, VoidCallback changed) {
  final advice = loadAdviceAtClose(store);
  if (advice == null) return const SizedBox.shrink();
  Future<void> keep() async {
    await store.keepLoad(advice);
    debugPrint('REAL_FLOW stage=load_advice action=keep');
    changed();
  }
  return LoadAdviceCard(
    advice: advice,
    onKeep: keep,
    onView: () async {
      debugPrint('REAL_FLOW stage=load_advice action=view');
      await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => LoadAdviceScreen(
        advice: advice, zones: store.zones, areaNames: loadAreaNames(store),
        onApply: () => applyLoadAdviceToVan(store, advice), onKeep: keep)));
      changed();
    },
  );
}
