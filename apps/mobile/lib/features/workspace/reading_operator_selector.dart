import 'package:flutter/material.dart';
import '../../theme/riderbiz_truck_icon.dart';

class ReadingOperatorSelector extends StatelessWidget {
  const ReadingOperatorSelector({required this.operators, required this.selectedId,
    required this.onChanged, this.enabled = true, this.compact = false, super.key});
  final List<({String id, String name})> operators;
  final String? selectedId;
  final ValueChanged<String> onChanged;
  final bool enabled, compact;
  @override
  Widget build(BuildContext context) {
    if (operators.length <= 1) {
      return compact ? Text(operators.firstOrNull?.name ?? '—') : const SizedBox.shrink();
    }
    final field = DropdownButtonHideUnderline(child: DropdownButton<String>(
        isDense: compact,
        dropdownColor: compact ? const Color(0xFF292F3D) : null,
        iconEnabledColor: compact ? Colors.white : null,
        style: compact ? const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17) : null,
        key: const Key('reading-operator-selector'),
        value: operators.any((o) => o.id == selectedId) ? selectedId : null,
        isExpanded: true,
        hint: const Text('Elige un operador'),
        items: [for (final operator in operators)
          DropdownMenuItem(value: operator.id, child: Text(operator.name,
            maxLines: 1, overflow: TextOverflow.ellipsis))],
        onChanged: !enabled ? null : (id) { if (id != null) onChanged(id); },
      ));
    if (compact) return field;
    return Padding(padding: const EdgeInsets.symmetric(vertical: 8),
      child: InputDecorator(
        decoration: const InputDecoration(labelText: 'Operador de las lecturas',
          prefixIcon: Padding(padding: EdgeInsets.all(12),
            child: RiderBizIcon(Icons.local_shipping_outlined, size: 24))),
        child: field));
  }
}
