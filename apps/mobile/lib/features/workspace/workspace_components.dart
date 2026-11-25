import 'dart:io';

import 'package:flutter/material.dart';

import '../../theme/riderbiz_truck_icon.dart';

import '../../theme/riderbiz_palette.dart';
import '../../theme/riderbiz_gradients.dart';
import 'workspace_finance.dart';

const rbMidnight = RiderBizPalette.midnight,
    rbVolt = RiderBizPalette.volt,
    rbAqua = RiderBizPalette.aqua,
    rbCloud = RiderBizPalette.cloud,
    rbGraphite = RiderBizPalette.graphite;

Color workAccent(BuildContext context, Color accent) {
  final palette = RiderBizPalette.of(context);
  return accent == rbVolt ? palette.chartExpense : palette.aquaInk;
}

class WorkPanel extends StatelessWidget {
  const WorkPanel({
    required this.child,
    this.color,
    this.panelKey,
    this.accent,
    this.emphasized = false,
    super.key,
  });
  final Widget child;
  final Color? color, accent;
  final Key? panelKey;
  final bool emphasized;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final id = panelKey is ValueKey<String>
        ? (panelKey as ValueKey<String>).value
        : '';
    // Quick actions keep their own surfaces and equal sizing, without an
    // additional card around the four cards.
    if (id == 'module-quick') {
      return Container(
        key: panelKey,
        margin: const EdgeInsets.only(bottom: 24),
        child: child,
      );
    }
    final base = color ?? theme.colorScheme.surface;
    final lightAccent = theme.brightness == Brightness.light &&
        (id == 'dashboard-next-stop' || id == 'module-accounts');
    return Container(
      key: panelKey,
      margin: const EdgeInsets.only(bottom: 18),
      clipBehavior: Clip.antiAlias,
      foregroundDecoration: lightAccent ? const BoxDecoration(
        gradient: LinearGradient(
          colors: [rbAqua, rbAqua, Colors.transparent, Colors.transparent],
          stops: [0, .008, .008, 1],
        ),
      ) : null,
      decoration: BoxDecoration(
        color: base,
        gradient: emphasized
            ? RiderBizGradients.finance(RiderBizPalette.of(context))
            : color == null
            ? RiderBizGradients.panel(RiderBizPalette.of(context))
            : RiderBizGradients.colored(
                base,
                foreground: RiderBizGradients.foregroundOn(base),
              ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Material(
          color: Colors.transparent,
          child: IconTheme.merge(
            data: IconThemeData(color: workAccent(context, accent ?? rbAqua)),
            child: child,
          ),
        ),
      ),
    );
  }
}

class WorkAvatar extends StatelessWidget {
  const WorkAvatar({this.path, this.size = 104, super.key});
  final String? path;
  final double size;
  @override
  Widget build(BuildContext context) => ClipOval(
    child: SizedBox(
      width: size,
      height: size,
      child: path == null
          ? ColoredBox(
              color: rbAqua.withValues(alpha: .18),
              child: Icon(
                Icons.person_outline,
                size: size * .44,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            )
          : Image.file(
              File(path!),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const ColoredBox(
                color: rbCloud,
                child: Icon(Icons.person_outline, color: rbMidnight),
              ),
            ),
    ),
  );
}

/// Keep vertical actions and form fields apart without doubling explicit gaps
/// or the bottom margin already provided by WorkPanel.
List<Widget> spaceWorkChildren(List<Widget> children) {
  bool explicitGap(Widget widget) =>
      widget is SizedBox && widget.child == null && (widget.height ?? 0) > 0;
  bool field(Widget widget) => widget is TextField || widget is FormField;
  final result = <Widget>[];
  Widget? previous;
  for (final child in children) {
    final before = previous;
    if (before != null &&
        !explicitGap(before) &&
        !explicitGap(child) &&
        before is! WorkPanel) {
      final beforeField = field(before), afterField = field(child);
      final beforeAction = before is ButtonStyleButton,
          afterAction = child is ButtonStyleButton;
      final gap =
          beforeField && afterField ||
              beforeField && afterAction ||
              beforeAction && afterField
          ? 18.0
          : beforeAction ||
                afterAction ||
                beforeField && child is ListTile ||
                before is ListTile && afterField ||
                before is Wrap && child is Wrap
          ? 12.0
          : 0.0;
      if (gap > 0) result.add(SizedBox(height: gap));
    }
    result.add(child);
    previous = child;
  }
  return result;
}

Widget workHeading(String text, {IconData? icon}) => Builder(
  builder: (context) {
    final title = Text(
      text,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: icon == null
          ? title
          : Row(
              children: [
                RiderBizIcon(icon, color: Theme.of(context).colorScheme.onSurface),
                Container(
                  height: 22,
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  color: Theme.of(context).dividerColor,
                ),
                Expanded(child: title),
              ],
            ),
    );
  },
);
Widget workNote(String text) => Builder(
  builder: (context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        height: 1.45,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  ),
);
Widget workEntry(
  String title,
  IconData icon,
  VoidCallback action, {
  String? subtitle,
}) => Builder(
  builder: (context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 3),
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: rbAqua.withValues(alpha: dark ? .16 : .12),
          borderRadius: BorderRadius.circular(13),
        ),
        child: RiderBizIcon(icon, color: workAccent(context, rbAqua), size: 22),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: Icon(Icons.chevron_right, color: dark ? rbVolt : rbMidnight),
      onTap: action,
    );
  },
);

class BalanceBars extends StatelessWidget {
  const BalanceBars({
    required this.income,
    required this.expenses,
    this.employee = false,
    super.key,
  });
  final List<int> income, expenses;
  final bool employee;
  @override
  Widget build(BuildContext context) {
    final hasData = [...income, ...expenses].any((v) => v != 0);
    final net =
        income.fold<int>(0, (a, b) => a + b) -
        expenses.fold<int>(0, (a, b) => a + b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          employee
              ? 'Gastos propios por semana'
              : 'Ingresos, gastos y balance por semana',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        Semantics(
          image: true,
          label: [
            for (var i = 0; i < income.length; i++)
              'Semana ${i + 1}: ${employee ? '' : 'ingresos ${euro(income[i])}, '}gastos ${euro(expenses[i])}',
          ].join('. '),
          child: SizedBox(
            height: 176,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    key: const Key('economic-balance-chart'),
                    painter: _BalanceChartPainter(
                      income,
                      expenses,
                      employee,
                      Theme.of(context).colorScheme.onSurface,
                      Theme.of(context).dividerColor,
                      RiderBizColors.of(context).finance,
                      RiderBizPalette.of(context).chartExpense,
                    ),
                  ),
                ),
                if (!hasData)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.only(left: 48, bottom: 20),
                      child: Text(
                        'Sin movimientos registrados',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            if (!employee)
              _legend('Ingresos', RiderBizColors.of(context).finance),
            _legend('Gastos', RiderBizPalette.of(context).chartExpense),
            if (!employee)
              _legend('Balance', Theme.of(context).colorScheme.onSurface),
          ],
        ),
        if (!employee)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Balance del periodo: ${euro(net)}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }

  Widget _legend(String text, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.circle, size: 10, color: color),
      const SizedBox(width: 5),
      Builder(
        builder: (context) => Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: RiderBizPalette.of(context).muted,
          ),
        ),
      ),
    ],
  );
}

class _BalanceChartPainter extends CustomPainter {
  const _BalanceChartPainter(
    this.income,
    this.expenses,
    this.employee,
    this.foreground,
    this.grid,
    this.incomeColor,
    this.expenseColor,
  );
  final List<int> income, expenses;
  final bool employee;
  final Color foreground, grid, incomeColor, expenseColor;
  @override
  void paint(Canvas canvas, Size size) {
    if (income.isEmpty || income.length != expenses.length) return;
    final balances = [
      for (var i = 0; i < income.length; i++) income[i] - expenses[i],
    ];
    final values = [
      0,
      ...expenses,
      if (!employee) ...income,
      if (!employee) ...balances,
    ];
    final lower = values.reduce((a, b) => a < b ? a : b).toDouble();
    final upper = values.reduce((a, b) => a > b ? a : b).toDouble();
    final range = upper == lower ? 100.0 : upper - lower;
    const left = 48.0, top = 8.0, bottom = 24.0;
    final height = size.height - top - bottom;
    final plotWidth = size.width - left - 4;
    double y(double value) => top + height * (1 - (value - lower) / range);
    void label(String text, Offset at, {double? width}) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: foreground,
            fontFamily: 'Poppins',
            fontSize: 11,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: width ?? 45);
      painter.paint(canvas, at);
    }

    for (var i = 0; i <= 3; i++) {
      final value = lower + range * i / 3;
      final py = y(value);
      canvas.drawLine(
        Offset(left, py),
        Offset(size.width, py),
        Paint()
          ..color = grid
          ..strokeWidth = .7,
      );
      final euros = value / 100;
      final amount = euros.abs() >= 10000
          ? '${(euros / 1000).toStringAsFixed(0)}k €'
          : '${euros.toStringAsFixed(0)} €';
      label(upper == lower && i > 0 ? '' : amount, Offset(0, py - 6));
    }
    final step = plotWidth / income.length;
    final bar = (step * .2).clamp(3.0, 14.0);
    final line = Path();
    for (var i = 0; i < income.length; i++) {
      final x = left + step * (i + .5);
      void drawBar(int value, double dx, Color color) {
        final zero = y(0), py = y(value.toDouble());
        if (value != 0) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(
                x + dx,
                py < zero ? py : zero,
                x + dx + bar,
                py > zero ? py : zero,
              ),
              const Radius.circular(3),
            ),
            Paint()..color = color,
          );
        }
      }

      if (!employee) drawBar(income[i], -bar - 2, incomeColor);
      drawBar(expenses[i], employee ? -bar / 2 : 2, expenseColor);
      final py = y(balances[i].toDouble());
      if (i == 0) {
        line.moveTo(x, py);
      } else {
        line.lineTo(x, py);
      }
      if (!employee) {
        canvas.drawCircle(Offset(x, py), 3, Paint()..color = foreground);
      }
      label('S${i + 1}', Offset(x - 7, size.height - 16), width: step);
    }
    if (!employee) {
      canvas.drawPath(
        line,
        Paint()
          ..color = foreground
          ..strokeWidth = 1.8
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_BalanceChartPainter old) =>
      old.income != income ||
      old.expenses != expenses ||
      old.employee != employee ||
      old.foreground != foreground ||
      old.grid != grid ||
      old.incomeColor != incomeColor ||
      old.expenseColor != expenseColor;
}
