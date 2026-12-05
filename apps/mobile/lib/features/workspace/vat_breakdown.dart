import 'package:flutter/material.dart';

import 'workspace_finance.dart' show euro;

/// The IVA lines under the result (approved by Danny, 05-12-2026): the IVA
/// of the rider's income and of their expenses, as an estimate. Nothing is
/// filed; IRPF is left out (DEC-2026-001).
class VatBreakdown extends StatelessWidget {
  const VatBreakdown({required this.vat, super.key});
  final Map vat;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall!;
    final muted = style.copyWith(color: style.color?.withValues(alpha: .78));
    if (vat['rate'] == null) {
      return Padding(padding: const EdgeInsets.only(top: 8), child: Text(
        'En Canarias, Ceuta y Melilla no se aplica el IVA: RiderBiz no estima el IGIC ni el IPSI.',
        key: const Key('vat-not-applicable'), style: muted));
    }
    Widget row(String label, int minor, Key key) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        Expanded(child: Text(label, style: muted)),
        Text(euro(minor), key: key, style: muted),
      ]));
    final unknown = vat['expensesUnknown'] as int? ?? 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Divider(height: 18),
      row('IVA de tus ingresos (${vat['rate']} %)', vat['incomeVat'] as int, const Key('vat-income')),
      row('IVA de tus gastos', vat['expenseVat'] as int, const Key('vat-expenses')),
      if (unknown > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Text(
        '$unknown ${unknown == 1 ? 'gasto sin IVA indicado cuenta' : 'gastos sin IVA indicado cuentan'} entero${unknown == 1 ? '' : 's'}.',
        key: const Key('vat-unknown-expenses'), style: muted)),
      Padding(padding: const EdgeInsets.only(top: 6), child: Text(
        'Estimación de apoyo. RiderBiz no presenta impuestos ni calcula IRPF.', style: muted)),
    ]);
  }
}
