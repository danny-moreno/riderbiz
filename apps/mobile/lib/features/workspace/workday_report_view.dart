import '../../theme/riderbiz_more_menu.dart';
import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import '../../theme/riderbiz_action_spacing.dart';

import '../../theme/riderbiz_truck_icon.dart';
import 'package:flutter/services.dart';

import '../../theme/riderbiz_logo.dart';
import '../../theme/riderbiz_palette.dart';
import '../../theme/riderbiz_gradients.dart';
import 'workspace_components.dart';
import 'workspace_finance.dart';
import 'workday_summary.dart';
import 'work_expense.dart';
import 'expense_document_views.dart';
import 'vat_breakdown.dart';

String _money(int minor, String currency) {
  if (currency == 'EUR') {
    return euro(minor);
  }
  return '${minor < 0 ? '-' : ''}${minor.abs() ~/ 100},'
      '${(minor.abs() % 100).toString().padLeft(2, '0')} $currency';
}

class WorkdaySummaryScreen extends StatelessWidget {
  const WorkdaySummaryScreen({required this.summary, required this.employee,
    this.history, this.onFixUnpriced, this.notice, super.key});
  /// Carga recomendada: shown under «He guardado tu jornada».
  final Widget? notice;
  final Map<String, dynamic> summary;
  /// Opens the operator rates so the rider can complete the missing tariff.
  final Future<void> Function(BuildContext reportContext)? onFixUnpriced;
  final bool employee;
  final List<Map<String, dynamic>>? history;
  int _count(String key) => summary[key] as int? ?? 0;

  Future<void> _copy(BuildContext context) async {
    try {
      await Clipboard.setData(ClipboardData(text: WorkdaySummary.csv(summary, employee: employee)));
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('He copiado el informe. Ya puedes pegarlo en tu hoja de cálculo.')));
    } on PlatformException {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('No he podido copiar el CSV. Inténtalo de nuevo.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = RiderBizPalette.of(context);
    final colors = RiderBizColors.of(context);
    final date = DateTime.parse(summary['closedAt'] as String).toLocal();
    final expenses = (summary['expenses'] as List)
        .where((e) => !employee || e['ownerOnly'] != true).toList();
    final spending = expenses.fold<int>(0, (sum, e) => sum + (e['minor'] as int));
    final incomes = Map<String, dynamic>.from(summary['incomeByCurrency'] as Map);
    // Closes from 05-12-2026 carry the IVA estimate; earlier ones keep their
    // amounts as recorded.
    final vat = !employee && summary['vat'] is Map && (summary['vat'] as Map)['rate'] != null
        ? summary['vat'] as Map : null;
    final groups = <(String, String), List<Map<String, dynamic>>>{};
    if (!employee) {
      for (final entry in summary['lines'] as List) {
        final line = Map<String, dynamic>.from(entry as Map);
        groups.putIfAbsent(('${line['operator']}', line['currency'] as String), () => []).add(line);
      }
    }
    final bodyStyle = theme.textTheme.bodySmall!;
    final titleStyle = theme.textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w700);
    return Scaffold(
      key: const Key('workday-closed-summary'),
      appBar: AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context),
        titleSpacing: RiderBizHeader.titleSpacing,
        title: RiderBizHeaderLogo(backgroundColor: theme.colorScheme.surface),
        actions: [Padding(padding: const EdgeInsets.only(right: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.check_circle, color: colors.delivered, size: 18),
            const SizedBox(width: 5),
            Text('Cerrada', style: titleStyle.copyWith(color: colors.delivered)),
          ])), const RiderBizMoreMenu()]),
      body: ListView(
        key: const Key('workday-report-list'),
        padding: EdgeInsets.fromLTRB(12, 6, 12, RiderBizActionSpacing.bottom(context, includeSystemPadding: true)),
        children: [
          if (summary['simulation'] == true) Container(
            key: const Key('report-simulation-banner'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: colors.finance.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(7)),
            child: Text('SIMULACIÓN · DATOS FICTICIOS', textAlign: TextAlign.center,
              style: bodyStyle.copyWith(fontWeight: FontWeight.w600))),
          Text('Informe de jornada', style: theme.textTheme.headlineSmall),
          Text('${dayLabel(date)} · ${summary['worker']}', style: bodyStyle),
          const SizedBox(height: 6),
          Row(children: [Icon(Icons.check_circle, color: colors.delivered, size: 18),
            const SizedBox(width: 6), Expanded(child: Text('He guardado tu jornada.', style: bodyStyle))]),
          ?notice,
          const SizedBox(height: 10),
          _ReportPanel(
            panelKey: const Key('report-result-panel'),
            gradient: RiderBizGradients.finance(palette),
            border: colors.finance.withValues(alpha: .4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(employee ? 'Gastos de trabajo' : 'Resultado registrado', style: titleStyle),
              Text(employee ? euro(spending) : euro(vat != null ? vat['resultBase'] as int
                  : ((incomes['EUR'] as int?) ?? 0) - spending),
                key: const Key('report-result'),
                style: TextStyle(fontSize: 34, height: 1.15,
                  fontWeight: FontWeight.w700, color: colors.finance)),
              if (!employee) ...[
                Text(vat != null ? 'Sin IVA · ingresos menos gastos · EUR' : 'Antes de impuestos · EUR', style: bodyStyle),
                const Divider(height: 18),
                LayoutBuilder(builder: (context, box) {
                  final income = _Metric(label: vat != null ? 'Ingresos sin IVA' : 'Ingresos',
                    amount: euro(vat != null ? vat['incomeBase'] as int : (incomes['EUR'] as int?) ?? 0),
                    amountKey: const Key('report-income'), color: colors.finance);
                  final cost = _Metric(label: vat != null ? 'Gastos sin IVA' : 'Gastos',
                    amount: euro(vat != null ? vat['expenseBase'] as int : spending),
                    amountKey: const Key('report-expenses'), color: palette.foreground);
                  if (box.maxWidth < 240 || MediaQuery.textScalerOf(context).scale(14) > 21) {
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [income, const SizedBox(height: 8), cost]);
                  }
                  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: income), const SizedBox(width: 12),
                    Container(width: 1, height: 40, color: theme.dividerColor),
                    const SizedBox(width: 12), Expanded(child: cost),
                  ]);
                }),
                if (!employee && summary['vat'] is Map) VatBreakdown(vat: summary['vat'] as Map),
                for (final entry in incomes.entries.where((e) => e.key != 'EUR')) ...[
                  const SizedBox(height: 8), _MoneyRow(label: 'Ingresos en ${entry.key}',
                    amount: _money(entry.value as int, entry.key), amountKey: ValueKey('report-income-${entry.key}')),
                ],
              ],
            ])),
          if (!employee && _count('unpriced') > 0) _ReportNotice(
            panelKey: const Key('report-unpriced-panel'), icon: Icons.error_outline,
            title: '${_count('unpriced')} ${_count('unpriced') == 1 ? 'servicio sin tarifa' : 'servicios sin tarifa'}',
            titleKey: const Key('report-unpriced'),
            detail: onFixUnpriced == null ? 'Su importe aún no está incluido.'
                : 'Su importe aún no está incluido. Toca para completar la tarifa.',
            onTap: onFixUnpriced == null ? null : () => onFixUnpriced!(context)),
          WorkdayActivityPanel(summary: summary),
          if (!employee) _ReportPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Ingresos por operador', style: titleStyle),
            Text('${groups.values.expand((lines) => lines).fold<int>(0, (sum, line) => sum + (line['count'] as int))} servicios con tarifa', style: bodyStyle),
            if (groups.isEmpty) Text('No hay servicios valorados en este cierre.', style: bodyStyle),
            for (final entry in groups.entries) ExpansionTile(
              tilePadding: EdgeInsets.zero, childrenPadding: EdgeInsets.zero,
              dense: true, minTileHeight: 48, visualDensity: VisualDensity.compact,
              leading: RiderBizIcon(Icons.local_shipping_outlined, size: 22, color: palette.foreground),
              trailing: const SizedBox.shrink(),
              title: _MoneyRow(label: entry.key.$1,
                amount: _money(entry.value.fold<int>(0, (sum, line) => sum + ((line['netTotalMinor'] ?? line['totalMinor']) as int)), entry.key.$2)),
              subtitle: Text('${entry.value.fold<int>(0, (sum, line) => sum + (line['count'] as int))} servicios', style: bodyStyle),
              children: [for (final line in entry.value) Padding(padding: const EdgeInsets.only(bottom: 10),
                child: _MoneyRow(label: '${line['kind'] == 'pickup' ? 'Recogidas' : 'Entregas'} · '
                  '${line['count']} servicios · tarifa v${line['tariffVersion']}',
                  amount: _money((line['netTotalMinor'] ?? line['totalMinor']) as int, line['currency'] as String)))],
            ),
          ])),
          _ReportPanel(child: ExpansionTile(tilePadding: EdgeInsets.zero, dense: true, minTileHeight: 48,
            leading: Icon(Icons.toll_outlined, color: palette.foreground),
            title: _MoneyRow(label: employee ? 'Detalle de gastos' : 'Gastos de la jornada',
              amount: euro(spending), color: palette.foreground), children: [
              if (expenses.isEmpty) Text('No hay gastos asignados a este cierre.', style: bodyStyle),
              for (final expense in expenses) Padding(padding: const EdgeInsets.only(bottom: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _MoneyRow(label: expense['category'] as String, amount: euro(expense['minor'] as int)),
                  if (WorkExpense.fromJson(Map<String, dynamic>.from(expense as Map)).receipt case final receipt?)
                    ExpenseReceiptTile(receipt: receipt),
                ])),
            ])),
          if (history case final closures?) Padding(padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton.icon(key: const Key('previous-workdays'),
              onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
                builder: (_) => WorkdayHistoryScreen(closures: closures, employee: employee,
                  excludeId: summary['id'] as String))),
              icon: const Icon(Icons.history),
              label: const Text('Jornadas anteriores', textAlign: TextAlign.center))),
          if (expenses.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton.icon(key: const Key('report-expense-bundle'),
              icon: const Icon(Icons.folder_zip_outlined), label: const Text('Informe y justificantes'),
              onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => ExpenseExportScreen(
                account: '${summary['simulation'] == true ? 'SIMULACIÓN · ' : ''}${summary['worker']}',
                period: dayLabel(date), expenses: [for (final e in expenses) WorkExpense.fromJson(Map<String, dynamic>.from(e as Map))],
                sourceCsv: WorkdaySummary.csv(summary, employee: employee),
                summary: [
                  'Entregas efectuadas: ${_count('delivered')}', 'Recogidas efectuadas: ${_count('collected')}',
                  if (!employee) ...[
                    for (final income in incomes.entries) 'Ingresos ${income.key}: ${_money(income.value as int, income.key)}',
                    'Resultado registrado antes de impuestos EUR: ${euro(((incomes['EUR'] as int?) ?? 0) - spending)}',
                  ],
                ],
              ))))),
          // The export belongs to the document, not to a fixed bottom toolbar.
          Tooltip(message: 'Copia el informe para pegarlo en una hoja de cálculo.',
            child: FilledButton.icon(key: const Key('copy-workday-csv'),
              onPressed: () => _copy(context), icon: const Icon(Icons.copy_outlined),
              label: const Text('Copiar CSV'))),
        ]),
    );
  }
}

/// «Tu reparto» of a closed workday: packages, results and origins. Shown in
/// the day report and in «Cuentas» on the day of a close (Danny, 05-12-2026).
class WorkdayActivityPanel extends StatelessWidget {
  const WorkdayActivityPanel({required this.summary, super.key});
  final Map<String, dynamic> summary;
  int _count(String key) => summary[key] as int? ?? 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final jobs = (summary['jobs'] as List).cast<Map>();
    final bodyStyle = theme.textTheme.bodySmall!;
    final titleStyle = theme.textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w700);
    final failed = _count('failedDeliveries') + _count('failedPickups');
    return _ReportPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LayoutBuilder(builder: (context, box) {
              final count = Text('${_count('total')} paquetes registrados', style: bodyStyle);
              if (MediaQuery.textScalerOf(context).scale(14) > 21 || box.maxWidth < 290) {
                return Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Text('Tu reparto', style: titleStyle), count]);
              }
              return Row(children: [Text('Tu reparto', style: titleStyle),
                const SizedBox(width: 8), Expanded(child: Align(alignment: Alignment.centerRight, child: count))]);
            }),
            const SizedBox(height: 10),
            LayoutBuilder(builder: (context, box) {
              final delivered = _Activity(label: 'Entregas', completed: _count('delivered') + _count('deliveredAtPoint'),
                total: jobs.where((j) => j['kind'] == 'delivery').length, icon: Icons.inventory_2_outlined);
              final collected = _Activity(label: 'Recogidas', completed: _count('collected'),
                total: jobs.where((j) => j['kind'] == 'pickup').length, icon: Icons.move_to_inbox_outlined);
              if (MediaQuery.textScalerOf(context).scale(14) > 21) {
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [delivered, const SizedBox(height: 8), collected]);
              }
              return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [Expanded(child: delivered), const SizedBox(width: 8), Expanded(child: collected)]));
            }),
            const SizedBox(height: 8),
            // Only with value for the rider: no notice for zero cases.
            if (failed > 0) _ReportNotice(embedded: true, icon: Icons.schedule_outlined,
              title: '$failed ${failed == 1 ? 'no efectuado' : 'no efectuados'}',
              detail: '${_count('failedDeliveries')} ${_count('failedDeliveries') == 1 ? 'entrega' : 'entregas'} y '
                '${_count('failedPickups')} ${_count('failedPickups') == 1 ? 'recogida' : 'recogidas'} no efectuadas'
                '${_count('returnedToOperator') > 0 ? '\n${_count('returnedToOperator')} entregas devueltas al operador, incluidas en las no efectuadas.' : ''}'),
            // RB-PUNTO-001: effected and paid with the delivery tariff (05-12-2026).
            if (_count('deliveredAtPoint') > 0) Text(
              '${_count('deliveredAtPoint')} ${_count('deliveredAtPoint') == 1 ? 'entrega' : 'entregas'} en punto de recogida · tarifa de entrega',
              key: const Key('report-delivered-at-point'), style: bodyStyle),
            if (_count('cancelled') > 0) Text('${_count('cancelled')} cancelados', style: bodyStyle),
            if (_count('pending') > 0) Text('${_count('pending')} pendientes', style: bodyStyle),
            if (_count('rescheduledDeliveries') > 0) Text('Entregas para otro día: ${_count('rescheduledDeliveries')}', style: bodyStyle),
            if (_count('rescheduledPickups') > 0) Text('Recogidas para otro día: ${_count('rescheduledPickups')}', style: bodyStyle),
            for (final job in jobs)
              if (job['status'] == 'rescheduled') Text(
                '${job['kind'] == 'pickup' ? 'Recogida' : 'Entrega'} #${job['originalId'] ?? job['id']} · '
                '${dayLabel(DateTime.parse(job['scheduledFor'] as String))}', style: bodyStyle),
            // Origin printed with the last-mile operator; counts only.
            for (final entry in WorkdaySummary.viaCounts(jobs).entries)
              Text('${entry.key}: ${entry.value} ${entry.value == 1 ? 'paquete' : 'paquetes'}',
                key: ValueKey('report-via-${entry.key}'), style: bodyStyle),
          ]));
  }
}

class _ReportPanel extends StatelessWidget {
  const _ReportPanel({required this.child, this.gradient, this.border, this.panelKey});
  final Widget child;
  final Gradient? gradient;
  final Color? border;
  final Key? panelKey;
  @override
  Widget build(BuildContext context) => Container(
    key: panelKey,
    margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      gradient: gradient ?? RiderBizGradients.panel(RiderBizPalette.of(context)),
      border: Border.all(color: border ?? Theme.of(context).dividerColor),
      borderRadius: BorderRadius.circular(12)),
    child: Material(color: Colors.transparent, child: child));
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.amount, required this.amountKey, required this.color});
  final String label, amount;
  final Key amountKey;
  final Color color;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: Theme.of(context).textTheme.bodySmall),
    Text(amount, key: amountKey, style: TextStyle(fontWeight: FontWeight.w700,
      color: color, fontSize: 20, height: 1.2)),
  ]);
}

class _ReportNotice extends StatelessWidget {
  const _ReportNotice({required this.title, required this.detail, required this.icon,
    this.titleKey, this.panelKey, this.embedded = false, this.onTap});
  final String title, detail;
  final VoidCallback? onTap;
  final IconData icon;
  final Key? titleKey, panelKey;
  final bool embedded;
  @override
  Widget build(BuildContext context) {
    final palette = RiderBizPalette.of(context);
    final colors = RiderBizColors.of(context);
    final base = Color.alphaBlend(colors.pending.withValues(alpha: .22), palette.surface);
    final panel = Container(
      key: panelKey,
      margin: EdgeInsets.only(bottom: embedded ? 0 : 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        gradient: RiderBizGradients.colored(base, foreground: palette.foreground),
        border: Border.all(color: colors.pending.withValues(alpha: .4)),
        borderRadius: BorderRadius.circular(10)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: colors.pending, size: 22), const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, key: titleKey, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
          Text(detail, style: Theme.of(context).textTheme.bodySmall),
        ])),
        if (onTap != null) Icon(Icons.chevron_right, color: colors.pending),
      ]));
    return onTap == null ? panel : InkWell(onTap: onTap, borderRadius: BorderRadius.circular(10), child: panel);
  }
}

class _MoneyRow extends StatelessWidget {
  const _MoneyRow({required this.label, required this.amount, this.color, this.amountKey});
  final String label, amount;
  final Color? color;
  final Key? amountKey;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final money = Text(amount, key: amountKey, style: Theme.of(context).textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w700, color: color ?? RiderBizColors.of(context).finance));
    final caption = Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600));
    if (MediaQuery.textScalerOf(context).scale(14) > 21 && box.maxWidth < 360) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start,
        children: [caption, const SizedBox(height: 4), money]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start,
      children: [Expanded(child: caption), const SizedBox(width: 8), Flexible(child: money)]);
  });
}

class _Activity extends StatelessWidget {
  const _Activity({required this.label, required this.completed, required this.total, required this.icon});
  final String label;
  final int completed, total;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
      Text('$completed de $total', style: const TextStyle(fontSize: 18, height: 1.25, fontWeight: FontWeight.w700)),
    ]);
    final symbol = Icon(icon, color: RiderBizColors.of(context).delivered, size: 28);
    final compact = MediaQuery.sizeOf(context).width < 380 &&
        MediaQuery.textScalerOf(context).scale(14) <= 21;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: RiderBizGradients.panel(RiderBizPalette.of(context)),
        border: Border.all(color: Theme.of(context).dividerColor), borderRadius: BorderRadius.circular(10)),
      child: Padding(padding: const EdgeInsets.all(8),
        child: compact
          ? Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [symbol, const SizedBox(height: 4), text])
          : Row(children: [symbol, const SizedBox(width: 8), Expanded(child: text)])));
  }
}

class WorkdayHistoryScreen extends StatelessWidget {
  const WorkdayHistoryScreen({required this.closures, required this.employee, this.excludeId, this.accountName, super.key});
  final List<Map<String, dynamic>> closures;
  final bool employee;
  final String? excludeId, accountName;
  @override
  Widget build(BuildContext context) {
    final entries = closures.where((c) => c['id'] != excludeId).toList()
      ..sort((a, b) => DateTime.parse(b['closedAt'] as String).compareTo(DateTime.parse(a['closedAt'] as String)));
    return Scaffold(key: const Key('workday-history'),
      appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context),
        title: Text(accountName == null ? 'Jornadas anteriores' : 'Jornadas de $accountName', maxLines: 2, softWrap: true)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (entries.isEmpty) const WorkPanel(
          child: Text('Aún no hay otras jornadas cerradas. Tus próximos cierres aparecerán aquí.')),
        for (final closure in entries) WorkPanel(key: ValueKey('closed-workday-${closure['id']}'),
          child: ListTile(contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.fact_check_outlined),
          title: Text(dayLabel(DateTime.parse(closure['closedAt'] as String).toLocal())),
          subtitle: Text('${closure['delivered']} entregas · ${closure['collected']} recogidas'
            '${closure['simulation'] == true ? '\nSIMULACIÓN · DATOS FICTICIOS' : ''}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
            builder: (_) => WorkdaySummaryScreen(summary: closure, employee: employee))),
        )),
      ]));
  }
}
