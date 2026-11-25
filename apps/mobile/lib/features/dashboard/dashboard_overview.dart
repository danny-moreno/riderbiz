import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/riderbiz_palette.dart';
import '../../theme/riderbiz_gradients.dart';
import '../onboarding/riderbiz_bubble_frame.dart';

class DashboardStatus extends StatelessWidget {
  const DashboardStatus({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    super.key,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        gradient: RiderBizGradients.panel(RiderBizPalette.of(context)),
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 23),
          const SizedBox(height: 4),
          Text(
            '$value',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );
}

class DashboardNavigation extends StatelessWidget {
  const DashboardNavigation({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  final List<NavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = dark ? RiderBizPalette.navyInk : Colors.white;
    final foreground = dark ? RiderBizPalette.paper : RiderBizPalette.navyInk;
    final secondary = dark ? const Color(0xFFD5DBEA) : RiderBizPalette.light.muted;
    return RiderBizBubbleDock(
      child: Material(
        key: const Key('riderbiz-navigation-surface'),
        color: background,
        child: Stack(
          children: [
            Positioned(
              top: 7, left: 0, right: 0,
              child: Divider(key: const Key('dashboard-nav-divider'), height: 1,
                thickness: 1, color: foreground.withValues(alpha: .18)),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (index, destination) in destinations.take(4).indexed) ...[
                    if (index == 2)
                      const Expanded(
                        child: Center(heightFactor: 1, child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: RiderBizMinimizeButton(docked: true),
                        )),
                      ),
                    Expanded(
                      child: _destination(context, index, destination,
                        foreground: foreground, secondary: secondary),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _destination(BuildContext context, int index, NavigationDestination destination,
      {required Color foreground, required Color secondary}) {
    final selected = index == selectedIndex;
    final color = selected ? foreground : secondary;
    return Semantics(
      selected: selected, button: true,
      child: InkWell(
        onTap: () => onSelected(index),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconTheme(
                data: IconThemeData(color: color, size: 24),
                child: selected ? (destination.selectedIcon ?? destination.icon) : destination.icon,
              ),
              const SizedBox(height: 4),
              // Reserve the taller of the two labels so choosing a tab cannot
              // move the content when the bold label wraps at larger scales.
              IndexedStack(
                alignment: Alignment.topCenter,
                index: selected ? 1 : 0,
                children: [
                  for (final weight in const [FontWeight.w500, FontWeight.w700])
                    Text(
                      destination.label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        height: 1.2,
                        color: color,
                        fontWeight: weight,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum DashboardGlyph { workday, route }

class DashboardNavIcon extends StatelessWidget {
  const DashboardNavIcon(this.glyph, {this.selected = false, super.key});
  final DashboardGlyph glyph;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(theme.size ?? 24),
      painter: _DashboardGlyphPainter(glyph, theme.color ?? Theme.of(context).colorScheme.onSurface, selected),
    );
  }
}

class _DashboardGlyphPainter extends CustomPainter {
  const _DashboardGlyphPainter(this.glyph, this.color, this.selected);
  final DashboardGlyph glyph;
  final Color color;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = selected ? 2 : 1.65
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    if (glyph == DashboardGlyph.route) {
      canvas.drawLine(const Offset(6.9, 15.1), const Offset(17.1, 8.9), pen);
      canvas.drawCircle(const Offset(4.5, 16.5), 2.8, selected ? fill : pen);
      canvas.drawCircle(const Offset(19.5, 7.5), 2.8, selected ? fill : pen);
      return;
    }
    // A parcel under the rising sun marks preparation at the start of a shift.
    canvas.drawArc(const Rect.fromLTRB(7.2, 6, 16.8, 15.6), math.pi, math.pi, false, pen);
    canvas.drawLine(const Offset(2, 11), const Offset(22, 11), pen);
    canvas.drawLine(const Offset(12, 1), const Offset(12, 3), pen);
    canvas.drawLine(const Offset(4.1, 4), const Offset(5.6, 5.5), pen);
    canvas.drawLine(const Offset(19.9, 4), const Offset(18.4, 5.5), pen);
    canvas.drawRRect(RRect.fromLTRBR(3, 13.5, 21, 22.5, const Radius.circular(1.7)), pen);
    canvas.drawPath(Path()..moveTo(10.5, 14)..lineTo(10.5, 17)
      ..lineTo(13.5, 17)..lineTo(13.5, 14), pen);
  }

  @override
  bool shouldRepaint(_DashboardGlyphPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.glyph != glyph || oldDelegate.selected != selected;
}

class DashboardIncomeTrend extends StatelessWidget {
  const DashboardIncomeTrend({required this.amounts, super.key});

  final List<int> amounts;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Ingresos de los últimos siete días en céntimos: ${amounts.join(', ')}',
    image: true,
    child: SizedBox(
      width: 78,
      height: 44,
      child: CustomPaint(
        painter: _OverviewLine(
          points: [
            for (final (index, amount) in amounts.indexed)
              Offset(index.toDouble(), -amount.toDouble()),
          ],
          color: RiderBizColors.of(context).finance,
        ),
      ),
    ),
  );
}

class DashboardStopPreview extends StatelessWidget {
  const DashboardStopPreview({
    required this.jobs,
    required this.stopOrder,
    super.key,
  });

  final List<Map<String, dynamic>> jobs;
  final Iterable<String> stopOrder;

  @override
  Widget build(BuildContext context) {
    final coordinates = <String, Offset>{};
    for (final job in jobs) {
      final id = job['stop'];
      final lat = job['lat'];
      final lon = job['lon'];
      if (id is String &&
          lat is num &&
          lon is num &&
          lat.isFinite &&
          lon.isFinite &&
          job['status'] == 'pending' &&
          (job['coordinatesVerified'] == true || job['fixture'] == true)) {
        coordinates.putIfAbsent(id, () => Offset(lon.toDouble(), -lat.toDouble()));
      }
    }
    final points = [
      for (final id in stopOrder)
        if (coordinates.containsKey(id)) coordinates[id]!,
    ];
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      image: true,
      label: points.isEmpty ? 'Parada' : 'Vista esquemática de las paradas',
      child: Container(
        width: 76,
        height: 52,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(9),
        ),
        child: points.isEmpty
            ? Icon(Icons.map_outlined, color: scheme.onSurface)
            : CustomPaint(
                painter: _OverviewLine(
                  points: points,
                  color: RiderBizColors.of(context).routeProgress,
                  markFirst: true,
                ),
              ),
      ),
    );
  }
}

class _OverviewLine extends CustomPainter {
  const _OverviewLine({
    required this.points,
    required this.color,
    this.markFirst = false,
  });

  final List<Offset> points;
  final Color color;
  final bool markFirst;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width < 12 || size.height < 12) return;
    final xs = points.map((point) => point.dx);
    final ys = points.map((point) => point.dy);
    final left = xs.reduce(math.min);
    final top = ys.reduce(math.min);
    final width = xs.reduce(math.max) - left;
    final height = ys.reduce(math.max) - top;
    final scaled = [
      for (final point in points)
        Offset(
          width == 0 ? size.width / 2 : 6 + (point.dx - left) / width * (size.width - 12),
          height == 0 ? size.height / 2 : 6 + (point.dy - top) / height * (size.height - 12),
        ),
    ];
    final path = Path()..moveTo(scaled.first.dx, scaled.first.dy);
    for (final point in scaled.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, paint);
    paint.style = PaintingStyle.fill;
    for (final (index, point) in scaled.indexed) {
      canvas.drawCircle(point, markFirst && index == 0 ? 5 : 2.5, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _OverviewLine oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.color != color ||
      oldDelegate.markFirst != markFirst;
}
