import '../../theme/riderbiz_more_menu.dart';
import 'accounts_balance_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/riderbiz_header.dart';

import '../../theme/riderbiz_action_spacing.dart';

import '../../theme/riderbiz_truck_icon.dart';

import '../../theme/riderbiz_gradients.dart';
import '../../theme/riderbiz_gradient_surfaces.dart';
import '../../theme/riderbiz_logo.dart';
import '../../theme/riderbiz_palette.dart';
import 'accounts_snapshot.dart';
import 'expense_document_views.dart';
import 'team_accounts.dart';
import 'workday_summary.dart';
import 'workday_summary_screen.dart';
import 'workspace_finance.dart';
import 'workspace_store.dart';
import 'vat_breakdown.dart';

String _amount(int minor, String currency) => currency == 'EUR' ? euro(minor)
    : '${minor < 0 ? '-' : ''}${minor.abs() ~/ 100},${(minor.abs() % 100).toString().padLeft(2, '0')} $currency';

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({required this.store, required this.employee,
    required this.onAddExpense, required this.onReports, required this.onHistory,
    this.initialDate, this.initialPeriod = AccountsPeriod.week,
    this.readOnly = false, this.accountName, this.embedded = false,
    this.hasSharedData = true, this.closedNow, this.closeNotice, this.onFixUnpriced, super.key});
  final WorkspaceStore store;
  final bool employee;
  final VoidCallback onAddExpense, onHistory;
  final ValueChanged<DateTime> onReports;
  final DateTime? initialDate;
  final AccountsPeriod initialPeriod;
  final bool readOnly, hasSharedData, embedded;
  final String? accountName;
  /// The close just made: «Cuentas» opens on its day with the whole report
  /// (Danny, 05-12-2026), instead of a separate report screen.
  final Map<String, dynamic>? closedNow;
  final Widget? closeNotice;
  final void Function(BuildContext context)? onFixUnpriced;
  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  late DateTime _anchor = widget.initialDate ?? DateTime.now();
  late AccountsPeriod _period = widget.initialPeriod;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      final range = AccountsRange(_period, _anchor);
      final data = AccountsSnapshot.read(widget.store, range, employee: widget.employee);
      final theme = Theme.of(context);
      final palette = RiderBizPalette.of(context);
      final colors = RiderBizColors.of(context);
      final operators = <(String, String), List<Map<String, dynamic>>>{};
      if (!widget.employee) {
        for (final line in data.lines) {
          operators.putIfAbsent((line['operator'].toString(), line['currency'] as String), () => []).add(line);
        }
      }
      final titleStyle = theme.textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w700);
      // On «Día», each close of that day brings its «Tu reparto» detail.
      final dayClosures = _period != AccountsPeriod.day || !widget.hasSharedData ? const <Map<String, dynamic>>[]
          : [for (final closure in widget.store.workdayClosures)
              if (DateTime.tryParse('${closure['closedAt']}') case final at? when range.contains(at)) closure];
      final closedNow = widget.closedNow;
      final showClose = closedNow != null && dayClosures.any((c) => c['id'] == closedNow['id']);
      return Scaffold(
        key: const Key('accounts-screen'),
        appBar: widget.embedded ? null : AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context), title: RiderBizHeaderLogo(backgroundColor: theme.colorScheme.surface), titleSpacing: 12, actions: [_more(context, range, data)]),
        body: ListView(key: const Key('accounts-list'),
          padding: EdgeInsets.fromLTRB(12, 6, 12, RiderBizActionSpacing.bottom(context, fallback: 16, includeSystemPadding: true)),
          children: [
            if (widget.store.isSimulation) Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: colors.finance.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(7)),
              child: Text('SIMULACIÓN · DATOS FICTICIOS', textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600))),
            Text(widget.employee ? 'Tus gastos de trabajo' : 'Cuentas', style: theme.textTheme.headlineSmall),
            if (widget.accountName case final name?) ...[
              Text(name, key: const Key('team-account-name'), style: theme.textTheme.titleLarge),
              Text('Consulta del administrador',
                style: theme.textTheme.bodySmall),
            ] else Text(widget.employee ? 'Tus gastos, ordenados por periodo.' : 'Así va tu negocio.'),
            if (!widget.hasSharedData) const Padding(padding: EdgeInsets.only(top: 8),
              child: Text('Pendiente de recibir el resumen de esta cuenta. Los importes aún no están disponibles.')),
            if (showClose) ...[
              const SizedBox(height: 6),
              Row(key: const Key('accounts-workday-saved'), children: [
                Icon(Icons.check_circle, color: colors.delivered, size: 18), const SizedBox(width: 6),
                Expanded(child: Text('He guardado tu jornada.', style: theme.textTheme.bodySmall))]),
              ?widget.closeNotice,
            ],
            const SizedBox(height: 14),
            _periodSelector(context),
            const SizedBox(height: 4),
            Row(children: [
              IconButton(tooltip: 'Periodo anterior', onPressed: () => setState(() => _anchor = range.move(-1)),
                icon: const Icon(Icons.chevron_left)),
              Expanded(child: Text(range.label, key: const Key('accounts-period-label'),
                textAlign: TextAlign.center, style: titleStyle)),
              IconButton(tooltip: 'Periodo siguiente', onPressed: () => setState(() => _anchor = range.move(1)),
                icon: const Icon(Icons.chevron_right)),
            ]),
            const SizedBox(height: 4),
            _AccountsPanel(gradient: RiderBizGradients.finance(palette),
              border: colors.finance.withValues(alpha: .4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(widget.employee ? 'Gastos registrados' : 'Resultado registrado', style: titleStyle),
                Text(widget.hasSharedData ? euro(widget.employee ? data.spending : data.result) : '—', key: const Key('accounts-result'),
                  style: TextStyle(fontSize: 34, height: 1.15, fontWeight: FontWeight.w700, color: colors.finance)),
                if (!widget.employee) ...[
                  Text(data.vatRate != null ? 'Sin IVA · ingresos menos gastos · EUR' : 'Antes de impuestos · EUR',
                    style: theme.textTheme.bodySmall),
                  const Divider(height: 18),
                  LayoutBuilder(builder: (context, box) {
                    final income = _AccountsMetric(label: data.vatRate != null ? 'Ingresos sin IVA' : 'Ingresos', amount: widget.hasSharedData ? euro(data.income) : '—',
                      amountKey: const Key('accounts-income'), color: colors.finance);
                    final spending = _AccountsMetric(label: data.vatRate != null ? 'Gastos sin IVA' : 'Gastos', amount: widget.hasSharedData ? euro(data.spending) : '—',
                      amountKey: const Key('accounts-spending'), color: palette.foreground);
                    if (box.maxWidth < 240 || MediaQuery.textScalerOf(context).scale(14) > 21) {
                      return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [income, const SizedBox(height: 8), spending]);
                    }
                    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: income), const SizedBox(width: 12),
                      Container(width: 1, height: 40, color: theme.dividerColor),
                      const SizedBox(width: 12), Expanded(child: spending),
                    ]);
                  }),
                  if (widget.hasSharedData && data.vat != null) VatBreakdown(vat: data.vat!),
                  for (final income in data.incomeByCurrency.entries.where((e) => e.key != 'EUR')) ...[
                    const SizedBox(height: 8),
                    _AccountsRow(label: 'Ingresos en ${income.key}',
                      amount: _amount(income.value, income.key), color: colors.finance),
                  ],
                ],
              ])),
            if (widget.hasSharedData) _AccountsPanel(child: AccountsBalanceChart(
              store: widget.store, range: range, employee: widget.employee)),
            if (!widget.employee && data.unpriced > 0) _AccountsNotice(
              key: const Key('accounts-unpriced'),
              text: '${data.unpriced} ${data.unpriced == 1 ? 'servicio sin tarifa' : 'servicios sin tarifa'}',
              detail: widget.onFixUnpriced == null || widget.readOnly ? 'Su importe aún no está incluido.'
                : 'Su importe aún no está incluido. Toca para completar la tarifa.',
              onTap: widget.onFixUnpriced == null || widget.readOnly ? null : () => widget.onFixUnpriced!(context)),
            for (final closure in dayClosures) WorkdayActivityPanel(
              key: ValueKey('accounts-activity-${closure['id']}'), summary: closure),
            if (data.undated > 0) _AccountsNotice(text: '${data.undated} servicios sin fecha válida',
              detail: 'No he podido asignarlos a un periodo. No se incluyen en estos importes.'),
            FilledButton.icon(key: const Key('accounts-add-expense'),
              onPressed: widget.readOnly
                ? (widget.hasSharedData ? () => _expenseDetails(context, data, null) : null)
                : widget.onAddExpense,
              icon: Icon(widget.readOnly ? Icons.receipt_long_outlined : Icons.add_card_outlined),
              label: Text(widget.readOnly ? 'Ver gastos' : 'Añadir gasto')),
            const SizedBox(height: 10),
            if (!widget.employee) _AccountsPanel(child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Ingresos por operador', style: titleStyle),
                if (operators.isEmpty) const Padding(padding: EdgeInsets.only(top: 8),
                  child: Text('No hay servicios con tarifa en este periodo.')),
                for (final entry in operators.entries) ExpansionTile(
                  tilePadding: EdgeInsets.zero, childrenPadding: EdgeInsets.zero,
                  dense: true, minTileHeight: 48, visualDensity: VisualDensity.compact,
                  leading: RiderBizIcon(Icons.local_shipping_outlined, size: 22, color: palette.foreground),
                  trailing: const SizedBox.shrink(),
                  title: _AccountsRow(label: entry.key.$1,
                    amount: _amount(entry.value.fold<int>(0, (sum, l) => sum + ((l['netTotalMinor'] ?? l['totalMinor']) as int)), entry.key.$2),
                    color: colors.finance),
                  children: [for (final line in entry.value) Padding(padding: const EdgeInsets.only(bottom: 10),
                    child: _AccountsRow(label: '${line['kind'] == 'pickup' ? 'Recogidas' : 'Entregas'} · '
                      '${line['count']} servicios · tarifa v${line['tariffVersion']}',
                      amount: _amount((line['netTotalMinor'] ?? line['totalMinor']) as int, line['currency'] as String), color: colors.finance))],
                ),
              ])),
            if (!widget.employee && !widget.readOnly) _teamIncome(context, range),
            _AccountsPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Gastos por categoría', style: titleStyle),
              if (data.expenses.isEmpty) const Padding(padding: EdgeInsets.only(top: 8),
                child: Text('Todavía no hay gastos registrados en este periodo.')),
              for (final entry in data.categories.entries) ListTile(
                key: ValueKey('accounts-category-${entry.key}'), contentPadding: EdgeInsets.zero,
                minVerticalPadding: 8,
                leading: Icon(_expenseIcon(entry.key), size: 22, color: palette.foreground),
                title: _AccountsRow(label: entry.key, amount: euro(entry.value), color: palette.foreground),
                onTap: () => _expenseDetails(context, data, entry.key),
              ),
            ])),
            // One button for the day, also with two closes on the same day.
            if (dayClosures.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2, bottom: 6),
              child: Tooltip(message: 'Copia el informe del día para pegarlo en una hoja de cálculo.',
                child: OutlinedButton.icon(key: const Key('accounts-copy-csv'),
                  onPressed: () => _copyCsv(context, dayClosures), icon: const Icon(Icons.copy_outlined),
                  label: Text(dayClosures.length == 1 ? 'Copiar CSV de la jornada'
                    : 'Copiar CSV del día · ${dayClosures.length} jornadas')))),
            const SizedBox(height: 10),
            Text(widget.employee ? 'Solo tus gastos de trabajo registrados.'
              : data.vatRate != null ? 'Importes registrados sin IVA. El IVA es una estimación; RiderBiz no presenta impuestos.'
              : 'Solo importes registrados. Sin estimar impuestos.', textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall),
          ]),
      );
    },
  );

  String _time(Map<String, dynamic> closure) {
    final at = DateTime.parse(closure['closedAt'] as String).toLocal();
    return '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _copyCsv(BuildContext context, List<Map<String, dynamic>> closures) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final text = closures.length == 1 ? WorkdaySummary.csv(closures.single, employee: widget.employee)
      : [for (final closure in closures)
          'Jornada cerrada a las ${_time(closure)}\n${WorkdaySummary.csv(closure, employee: widget.employee)}',
        ].join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    messenger?.showSnackBar(const SnackBar(content: Text('Informe copiado.')));
  }

  Widget _more(BuildContext context, AccountsRange range, AccountsSnapshot data) =>
    RiderBizMoreMenu(items: [
      PopupMenuItem(key: const Key('accounts-history'), value: widget.onHistory,
        child: const Text('Jornadas anteriores')),
      PopupMenuItem(key: const Key('accounts-reports'),
        value: () => widget.onReports(_anchor),
        child: Text(widget.employee ? 'Resumen de trabajo' : 'Informes')),
      if (data.expenses.isNotEmpty && !widget.readOnly)
        PopupMenuItem(key: const Key('accounts-expense-bundle'),
          child: const Text('Preparar informe y justificantes'),
          value: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => ExpenseExportScreen(
            account: '${widget.store.isSimulation ? 'SIMULACIÓN · ' : ''}${widget.store.name}',
            period: range.label, expenses: data.expenses,
            summary: widget.employee ? ['Gastos de trabajo'] : [
              'Ingresos registrados EUR: ${euro(data.income)}',
              'Resultado registrado antes de impuestos EUR: ${euro(data.result)}',
              'Servicios sin tarifa completa: ${data.unpriced}',
              for (final income in data.incomeByCurrency.entries.where((e) => e.key != 'EUR'))
                'Ingresos ${income.key}: ${_amount(income.value, income.key)}',
            ],
          )))),
    ]);

  Widget _teamIncome(BuildContext context, AccountsRange range) {
    final team = TeamAccounts.read(widget.store);
    final colors = RiderBizColors.of(context);
    return _AccountsPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Ingresos por equipo', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      Text('Por repartidor · separado de tu actividad', style: Theme.of(context).textTheme.bodySmall),
      if (!team.available) const Padding(padding: EdgeInsets.only(top: 8),
        child: Text('Las cuentas del equipo estarán disponibles al activar el enlace entre cuentas reales.')),
      if (team.available && team.members.isEmpty) const Padding(padding: EdgeInsets.only(top: 8),
        child: Text('Todavía no hay repartidores enlazados al equipo.')),
      for (final member in team.members) Builder(builder: (context) {
        final projection = member.project();
        final snapshot = AccountsSnapshot.read(projection, range, employee: false);
        projection.dispose();
        final amounts = snapshot.incomeByCurrency.entries.toList();
        final amount = !member.received ? 'Pendiente'
          : amounts.isEmpty ? euro(0)
          : amounts.map((entry) => _amount(entry.value, entry.key)).join(' · ');
        return ListTile(key: ValueKey('team-income-${member.id}'),
          contentPadding: EdgeInsets.zero, minVerticalPadding: 8,
          leading: const Icon(Icons.badge_outlined, size: 22),
          title: _AccountsRow(label: member.name, amount: amount, color: colors.finance),
          subtitle: Text(member.received
            ? '${snapshot.completed} servicios${snapshot.unpriced > 0 ? ' · ${snapshot.unpriced} sin tarifa' : ''}'
            : 'Pendiente de resumen'),
          trailing: const Icon(Icons.chevron_right, size: 18),
          onTap: () => openTeamAccount(context, member: member, date: _anchor, period: _period),
        );
      }),
    ]));
  }

  Widget _periodSelector(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final colors = RiderBizColors.of(context);
    Widget button(AccountsPeriod period) => Semantics(selected: _period == period,
      child: TextButton(key: ValueKey('accounts-period-${period.name}'),
        onPressed: () => setState(() => _period = period),
        style: TextButton.styleFrom(minimumSize: const Size(48, 48),
          backgroundColor: _period == period ? colors.finance : Colors.transparent,
          foregroundColor: _period == period
            ? RiderBizGradients.foregroundOn(colors.finance) : Theme.of(context).colorScheme.onSurface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
        child: Text(switch (period) {
          AccountsPeriod.day => 'Día', AccountsPeriod.week => 'Semana', AccountsPeriod.month => 'Mes',
        }, textAlign: TextAlign.center)));
    final stacked = MediaQuery.textScalerOf(context).scale(14) > 21;
    return DecoratedBox(decoration: BoxDecoration(
      border: Border.all(color: colors.finance.withValues(alpha: .6)), borderRadius: BorderRadius.circular(10)),
      child: stacked
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final period in AccountsPeriod.values) button(period)])
        : Row(children: [for (final period in AccountsPeriod.values) Expanded(child: button(period))]));
  });

  IconData _expenseIcon(String category) {
    final normalized = category.toLowerCase();
    if (normalized.contains('combustible')) {
      return Icons.local_gas_station_outlined;
    }
    if (normalized.contains('mantenimiento')) {
      return Icons.build_outlined;
    }
    return Icons.payments_outlined;
  }

  Future<void> _expenseDetails(BuildContext context, AccountsSnapshot data, String? category) =>
      showRiderBizGradientBottomSheet<void>(context: context, isScrollControlled: true,
        useSafeArea: true, builder: (context) => SafeArea(top: false,
          child: ConstrainedBox(constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
              Row(children: [Expanded(child: Text(category ?? 'Gastos de ${widget.accountName}', style: Theme.of(context).textTheme.titleLarge)),
                IconButton(tooltip: 'Cerrar gastos', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close))]),
              for (final expense in data.expenses.where((e) => category == null || e.category == category)) Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _AccountsRow(label: dayLabel(expense.date.toLocal()), amount: euro(expense.minor),
                    color: Theme.of(context).colorScheme.onSurface),
                  if (category == null) Text(expense.category),
                  if (expense.note.isNotEmpty) Text(expense.note),
                  if (!widget.readOnly) if (expense.receipt case final receipt?) ExpenseReceiptTile(receipt: receipt),
                ])),
              const Text('Justificante y tratamiento fiscal pendientes de revisión.'),
              const SizedBox(height: 12),
              OutlinedButton.icon(onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close), label: const Text('Cerrar')),
            ]))));
}

class _AccountsPanel extends StatelessWidget {
  const _AccountsPanel({required this.child, this.gradient, this.border});
  final Widget child;
  final Gradient? gradient;
  final Color? border;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(gradient: gradient ?? RiderBizGradients.panel(RiderBizPalette.of(context)),
      border: Border.all(color: border ?? Theme.of(context).dividerColor), borderRadius: BorderRadius.circular(12)),
    child: Material(color: Colors.transparent, child: child));
}

class _AccountsMetric extends StatelessWidget {
  const _AccountsMetric({required this.label, required this.amount, required this.color, required this.amountKey});
  final String label, amount;
  final Color color;
  final Key amountKey;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: Theme.of(context).textTheme.bodySmall),
    Text(amount, key: amountKey, style: TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w700, color: color)),
  ]);
}

class _AccountsRow extends StatelessWidget {
  const _AccountsRow({required this.label, required this.amount, required this.color});
  final String label, amount;
  final Color color;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final value = Text(amount, style: Theme.of(context).textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w700, color: color));
    final caption = Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600));
    if (MediaQuery.textScalerOf(context).scale(14) > 21 && box.maxWidth < 360) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start,
        children: [caption, const SizedBox(height: 4), value]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start,
      children: [Expanded(child: caption), const SizedBox(width: 8), Flexible(child: value)]);
  });
}

class _AccountsNotice extends StatelessWidget {
  const _AccountsNotice({required this.text, required this.detail, this.onTap, super.key});
  final String text, detail;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final colors = RiderBizColors.of(context);
    final palette = RiderBizPalette.of(context);
    final base = Color.alphaBlend(colors.pending.withValues(alpha: .22), palette.surface);
    final notice = Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(gradient: RiderBizGradients.colored(base, foreground: palette.foreground),
        border: Border.all(color: colors.pending.withValues(alpha: .4)), borderRadius: BorderRadius.circular(10)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.error_outline, color: colors.pending, size: 22), const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
          Text(detail, style: Theme.of(context).textTheme.bodySmall),
        ])),
        if (onTap != null) Icon(Icons.chevron_right, color: palette.foreground, size: 20),
      ]));
    return onTap == null ? notice
      : Semantics(button: true, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: notice));
  }
}

/// Both entry points use the same isolated, read-only account screen.
Future<void> openTeamAccount(BuildContext context, {required TeamMemberAccount member,
  required DateTime date, AccountsPeriod period = AccountsPeriod.day}) async {
  await Navigator.of(context).push<void>(MaterialPageRoute<void>(
    builder: (_) => _TeamAccountDetail(member: member, date: date, period: period)));
}

class _TeamAccountDetail extends StatefulWidget {
  const _TeamAccountDetail({required this.member, required this.date, required this.period});
  final TeamMemberAccount member;
  final DateTime date;
  final AccountsPeriod period;
  @override
  State<_TeamAccountDetail> createState() => _TeamAccountDetailState();
}

class _TeamAccountDetailState extends State<_TeamAccountDetail> {
  late final WorkspaceStore _projection = widget.member.project();
  @override
  void dispose() {
    _projection.dispose();
    super.dispose();
  }
  void _history({DateTime? month}) {
    final closures = _projection.workdayClosures.where((closure) {
      if (month == null) {
        return true;
      }
      final date = DateTime.parse(closure['closedAt'] as String).toLocal();
      return date.year == month.year && date.month == month.month;
    }).toList();
    Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => WorkdayHistoryScreen(
      closures: closures, employee: false, accountName: widget.member.name)));
  }
  @override
  Widget build(BuildContext context) => AccountsScreen(
    key: ValueKey('team-account-${widget.member.id}'),
    store: _projection, employee: false, readOnly: true,
    accountName: widget.member.name,
    hasSharedData: widget.member.received,
    initialDate: widget.date, initialPeriod: widget.period,
    onAddExpense: () {}, onHistory: _history, onReports: (date) => _history(month: date),
  );
}
