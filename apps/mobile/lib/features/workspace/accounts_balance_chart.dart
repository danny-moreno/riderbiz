import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/riderbiz_palette.dart';
import 'accounts_snapshot.dart';
import 'workspace_finance.dart';
import 'workspace_store.dart';

/// One slot of the chart: a day (day/week views) or a Monday–Sunday block
/// clipped to the month (month view, from day 1 to the month's last day).
/// [end] is exclusive, local time. A [future] slot has not started yet: it
/// keeps its place on the axis but is never drawn as 0 € (Danny, 25/11/2026).
class AccountsBalancePoint {
  const AccountsBalancePoint(this.date, this.income, this.spending,
    // ignore: prefer_initializing_formals
    {DateTime? end, this.future = false}) : _end = end;
  final DateTime date;
  final DateTime? _end;
  final int income, spending;
  final bool future;
  DateTime get end => _end ?? DateTime(date.year, date.month, date.day + 1);
  int get balance => income - spending;
  bool get isDay => end == DateTime(date.year, date.month, date.day + 1);
}

DateTime _day(DateTime value) {
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// The slots of [range]: every day of a day or week (always Monday to
/// Sunday, whole week), and Monday–Sunday blocks inside the month.
List<AccountsBalancePoint> accountsBalancePoints(WorkspaceStore store,
  AccountsRange range, {required bool employee, DateTime? today}) {
  final now = _day(today ?? DateTime.now());
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final spans = <(DateTime, DateTime)>[];
  if (range.period == AccountsPeriod.month) {
    for (var from = range.start; from.isBefore(range.end);) {
      final nextMonday = DateTime(from.year, from.month, from.day - from.weekday + 8);
      final to = nextMonday.isBefore(range.end) ? nextMonday : range.end;
      spans.add((from, to));
      from = to;
    }
  } else {
    for (var day = range.start; day.isBefore(range.end);
      day = DateTime(day.year, day.month, day.day + 1)) {
      spans.add((day, DateTime(day.year, day.month, day.day + 1)));
    }
  }
  return [
    for (final (from, to) in spans)
      if (!from.isBefore(tomorrow)) AccountsBalancePoint(from, 0, 0, end: to, future: true)
      else (() {
        final data = AccountsSnapshot.read(store,
          AccountsRange.between(from, to.isBefore(tomorrow) ? to : tomorrow), employee: employee);
        return AccountsBalancePoint(from, employee ? 0 : data.income, data.spending, end: to);
      })(),
  ];
}

const _weekdays = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

/// Short label under the axis: "24/11" for a day, "3–9" for a week block.
String accountsSlotAxisLabel(AccountsBalancePoint p) {
  if (p.isDay) return '${p.date.day}/${p.date.month}';
  final last = DateTime(p.end.year, p.end.month, p.end.day - 1);
  return '${p.date.day}–${last.day}';
}

/// Full label shown when a slot is touched.
String accountsSlotTitle(AccountsBalancePoint p) {
  if (p.isDay) {
    return '${_weekdays[p.date.weekday - 1]} ${p.date.day} ${_months[p.date.month - 1]}';
  }
  final last = DateTime(p.end.year, p.end.month, p.end.day - 1);
  return '${p.date.day}–${last.day} ${_months[last.month - 1]}';
}

/// Indices of the slots that get a label under the chart: all of them up
/// to 7 (a week, or a month's weekly blocks); otherwise sparse, no overlap.
List<int> accountsAxisLabels(int count) {
  if (count <= 0) return const [];
  if (count <= 7) return [for (var i = 0; i < count; i++) i];
  final labels = [for (var i = 0; i < count; i += 7) i];
  if (count - 1 - labels.last < 3) labels.removeLast();
  return [...labels, count - 1];
}

/// Shared by painter, axis and touch: [_chartInset] px margins, slots
/// spread evenly, so each label and touch sits exactly on its point.
const double _chartInset = 14;
double _pointX(int index, int count, double width) => count == 1
  ? width / 2 : _chartInset + (width - 2 * _chartInset) * index / (count - 1);

class AccountsBalanceChart extends StatefulWidget {
  const AccountsBalanceChart({required this.store, required this.range,
    required this.employee, this.today, super.key});
  final WorkspaceStore store;
  final AccountsRange range;
  final bool employee;
  /// Injectable clock for tests; the app uses the phone's local date.
  final DateTime? today;
  @override
  State<AccountsBalanceChart> createState() => _AccountsBalanceChartState();
}

class _AccountsBalanceChartState extends State<AccountsBalanceChart> {
  int? _selected;

  @override
  void didUpdateWidget(AccountsBalanceChart old) {
    super.didUpdateWidget(old);
    if (old.range.start != widget.range.start || old.range.period != widget.range.period) {
      _selected = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final employee = widget.employee;
    final month = widget.range.period == AccountsPeriod.month;
    final points = accountsBalancePoints(widget.store, widget.range,
      employee: employee, today: widget.today);
    final title = Text(month ? 'Evolución semanal · EUR' : 'Evolución diaria · EUR',
      style: theme.textTheme.titleSmall);
    if (points.every((p) => p.future)) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        title, const SizedBox(height: 8), const Text('Este periodo aún no ha empezado.'),
      ]);
    }
    final colors = RiderBizColors.of(context);
    final palette = RiderBizPalette.of(context);
    final balanceColor = theme.brightness == Brightness.dark
      ? RiderBizPalette.volt : RiderBizPalette.midnight;
    final series = [
      if (!employee) ('Ingresos', colors.finance, [for (final p in points) p.income]),
      ('Gastos', palette.chartExpense, [for (final p in points) p.spending]),
      if (!employee) ('Balance', balanceColor, [for (final p in points) p.balance]),
    ];
    final drawn = [for (final (i, p) in points.indexed) if (!p.future) i];
    final values = [for (final s in series) for (final i in drawn) s.$3[i]];
    final low = values.fold<int>(0, math.min), high = values.fold<int>(0, math.max);
    final current = _selected;
    final selected = current != null && current < points.length && !points[current].future
      ? current : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      title,
      const SizedBox(height: 8),
      Wrap(spacing: 16, runSpacing: 4, children: [for (final s in series)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.show_chart, size: 18, color: s.$2), const SizedBox(width: 4), Text(s.$1),
        ])]),
      const SizedBox(height: 8),
      _SelectedValues(key: const Key('accounts-chart-selected'),
        point: selected == null ? null : points[selected], employee: employee,
        incomeColor: colors.finance, balanceColor: balanceColor),
      const SizedBox(height: 4),
      Text('${euro(high)} · máximo de ${month ? 'una semana' : 'un día'}',
        key: const Key('accounts-chart-high'), style: theme.textTheme.bodySmall),
      Semantics(key: const Key('accounts-balance-chart'), label: [
        for (final p in points) if (!p.future) '${accountsSlotTitle(p)}: '
          '${employee ? '' : 'ingresos ${euro(p.income)}, '}'
          'gastos ${euro(p.spending)}${employee ? '' : ', balance ${euro(p.balance)}'}',
      ].join('; '),
        child: LayoutBuilder(builder: (context, box) {
          void pick(Offset at) {
            int? best;
            double distance(int i) => (_pointX(i, points.length, box.maxWidth) - at.dx).abs();
            for (final i in drawn) {
              if (best == null || distance(i) < distance(best)) best = i;
            }
            if (best != _selected) setState(() => _selected = best);
          }
          return GestureDetector(key: const Key('accounts-chart-touch'),
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => pick(d.localPosition),
            onHorizontalDragUpdate: (d) => pick(d.localPosition),
            child: SizedBox(height: 140, width: double.infinity, child: CustomPaint(
              painter: _BalancePainter(series: series, drawn: drawn, count: points.length,
                selected: selected, low: low.toDouble(),
                high: high == low ? low + 1.0 : high.toDouble(),
                grid: theme.dividerColor, marker: palette.foreground))));
        })),
      Text(euro(low), style: theme.textTheme.bodySmall),
      _SlotAxis(points: points),
    ]);
  }
}

class _SelectedValues extends StatelessWidget {
  const _SelectedValues({required this.point, required this.employee,
    required this.incomeColor, required this.balanceColor, super.key});
  final AccountsBalancePoint? point;
  final bool employee;
  final Color incomeColor, balanceColor;
  @override
  Widget build(BuildContext context) {
    final p = point;
    if (p == null) {
      return Text('Toca el gráfico para ver los importes.',
        style: Theme.of(context).textTheme.bodySmall);
    }
    TextSpan value(String label, int amount, [Color? color]) => TextSpan(children: [
      TextSpan(text: '$label '),
      TextSpan(text: euro(amount), style: TextStyle(fontWeight: FontWeight.w700, color: color)),
    ]);
    return Text.rich(TextSpan(style: Theme.of(context).textTheme.bodyMedium, children: [
      TextSpan(text: '${accountsSlotTitle(p)}  ', style: const TextStyle(fontWeight: FontWeight.w700)),
      if (!employee) ...[value('Ingresos', p.income, incomeColor), const TextSpan(text: ' · ')],
      value('Gastos', p.spending),
      if (!employee) ...[const TextSpan(text: ' · '), value('Balance', p.balance, balanceColor)],
    ]));
  }
}

class _SlotAxis extends StatelessWidget {
  const _SlotAxis({required this.points});
  final List<AccountsBalancePoint> points;
  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    const labelWidth = 42.0;
    return LayoutBuilder(builder: (context, box) => SizedBox(
      height: (style?.fontSize ?? 12) * MediaQuery.textScalerOf(context).scale(1) * 1.6,
      child: Stack(clipBehavior: Clip.none, children: [
        for (final i in accountsAxisLabels(points.length)) Positioned(
          left: (_pointX(i, points.length, box.maxWidth) - labelWidth / 2)
            .clamp(0.0, math.max(0.0, box.maxWidth - labelWidth)),
          width: labelWidth, top: 0,
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(accountsSlotAxisLabel(points[i]),
            key: Key('accounts-chart-day-$i'), maxLines: 1, softWrap: false, style: style))),
      ])));
  }
}

class _BalancePainter extends CustomPainter {
  _BalancePainter({required this.series, required this.drawn, required this.count,
    required this.selected, required this.low, required this.high,
    required this.grid, required this.marker});
  final List<(String, Color, List<int>)> series;
  final List<int> drawn;
  final int count;
  final int? selected;
  final double low, high;
  final Color grid, marker;
  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromLTRB(_chartInset, 6, size.width - _chartInset, size.height - 6);
    double y(num value) => area.bottom - (value - low) / (high - low) * area.height;
    final gridPaint = Paint()..color = grid..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final position = area.top + area.height * i / 4;
      canvas.drawLine(Offset(area.left, position), Offset(area.right, position), gridPaint);
    }
    canvas.drawLine(Offset(area.left, y(0)), Offset(area.right, y(0)), gridPaint);
    // A tick marks every slot, future ones included, so the whole period is
    // visible without inventing 0 € values.
    for (var i = 0; i < count; i++) {
      final x = _pointX(i, count, size.width);
      canvas.drawLine(Offset(x, area.bottom), Offset(x, area.bottom + 5), gridPaint);
    }
    final pick = selected;
    if (pick != null) {
      final x = _pointX(pick, count, size.width);
      canvas.drawLine(Offset(x, area.top), Offset(x, area.bottom),
        Paint()..color = marker.withValues(alpha: 0.5)..strokeWidth = 1.5);
    }
    for (final s in series) {
      final path = Path();
      final paint = Paint()..color = s.$2..strokeWidth = 2..style = PaintingStyle.stroke;
      for (final (n, i) in drawn.indexed) {
        final position = Offset(_pointX(i, count, size.width), y(s.$3[i]));
        if (n == 0) { path.moveTo(position.dx, position.dy); }
        else { path.lineTo(position.dx, position.dy); }
        canvas.drawCircle(position, i == pick ? 4.5 : 2.5, Paint()..color = s.$2);
      }
      canvas.drawPath(path, paint);
    }
  }
  @override
  bool shouldRepaint(_BalancePainter oldDelegate) => true;
}
