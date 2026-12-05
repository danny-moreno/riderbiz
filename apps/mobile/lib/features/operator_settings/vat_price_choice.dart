import 'package:flutter/material.dart';

import '../../theme/riderbiz_palette.dart';
import '../workspace/workspace_components.dart';

/// «Tus precios son: Sin IVA · Con IVA» (approved by Danny, 05-12-2026).
/// One tap; «Sin IVA» by default, as prices are usually agreed between a
/// company and a self-employed rider. RiderBiz never fills in the prices.
class VatPriceChoice extends StatelessWidget {
  const VatPriceChoice({required this.includesVat, required this.onChanged, super.key});
  final bool includesVat;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = RiderBizPalette.of(context);
    // Same chips as «¿Durante cuánto tiempo?»; the label on its own line so
    // both options stay together (Danny, 05-12-2026).
    Widget chip(String label, bool value) {
      final selected = includesVat == value;
      return ChoiceChip(
        key: ValueKey('prices-vat-${value ? 'included' : 'excluded'}'),
        label: SizedBox(width: double.infinity, child: Text(label, textAlign: TextAlign.center)),
        selected: selected,
        showCheckmark: false,
        selectedColor: rbVolt,
        labelStyle: TextStyle(
          color: selected ? rbMidnight : palette.foreground,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        onSelected: onChanged == null ? null : (_) => onChanged!(value),
      );
    }
    // Equal halves with one gap and the same space above and below
    // (Danny, 05-12-2026).
    return Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Tus precios son:'),
        const SizedBox(height: 8),
        EqualChoiceRow(children: [chip('Sin IVA', false), chip('Con IVA', true)]),
      ]));
  }
}

/// Choice chips in equal parts with one even gap; stacked with very large
/// text so nothing is cut (accessibility).
class EqualChoiceRow extends StatelessWidget {
  const EqualChoiceRow({required this.children, super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(14) > 21) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, child) in children.indexed) ...[if (i > 0) const SizedBox(height: 8), child],
      ]);
    }
    return Row(children: [
      for (final (i, child) in children.indexed) ...[if (i > 0) const SizedBox(width: 12), Expanded(child: child)],
    ]);
  }
}
