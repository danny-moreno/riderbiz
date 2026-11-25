import 'package:flutter/material.dart';

/// Container change question approved by Danny (24/11/2026). Riders read one
/// operator's container at a time; 90 s without saving a package usually
/// means another container. Shown under the reading box, never over it.
class ContainerChangePanel extends StatelessWidget {
  const ContainerChangePanel({
    super.key,
    required this.current,
    required this.others,
    required this.onKeep,
    required this.onSelect,
    this.idleLabel = '1:30',
  });

  final String current;
  final List<({String id, String name})> others;
  final VoidCallback onKeep;
  final ValueChanged<String> onSelect;
  final String idleLabel;

  static const _surface = Color(0xFF191F2D);
  static const _lime = Color(0xFFC1F019);
  static const _amber = Color(0xFFFFB800);
  static const _ink = Color(0xFF102D33);

  /// Operators the rider uses most come first; the current one is left out.
  static List<({String id, String name})> ordered(
      List<({String id, String name})> operators, String? currentId, Map<String, int> uses) {
    final list = operators.where((o) => o.id != currentId).toList();
    list.sort((a, b) => (uses[b.id] ?? 0).compareTo(uses[a.id] ?? 0));
    return list;
  }

  @override
  Widget build(BuildContext context) => Material(
    key: const ValueKey('container-change-panel'),
    color: _surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: _amber, width: 2),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('¿Sigues con $current?',
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text('$idleLabel sin lecturas. ¿Cambiaste de contenedor?',
              style: const TextStyle(color: Color(0xFFCFD6E2), fontSize: 13)),
          const SizedBox(height: 10),
          FilledButton(
            key: const ValueKey('container-keep'),
            style: FilledButton.styleFrom(backgroundColor: _lime, foregroundColor: _ink,
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: onKeep,
            child: Text('Sí, sigo con $current',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          if (others.isNotEmpty) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final o in others) Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: OutlinedButton(
                    key: ValueKey('container-operator-${o.id}'),
                    style: OutlinedButton.styleFrom(foregroundColor: _lime,
                        side: const BorderSide(color: _lime, width: 2),
                        minimumSize: const Size(48, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    onPressed: () => onSelect(o.id),
                    child: Text(o.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ]),
            ),
          ],
        ],
      ),
    ),
  );
}
