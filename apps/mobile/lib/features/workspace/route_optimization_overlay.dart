import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/riderbiz_palette.dart';
import 'workspace_components.dart';

class RouteOptimizationOverlay extends StatefulWidget {
  const RouteOptimizationOverlay({this.initialRoute = true, super.key});
  final bool initialRoute;
  @override
  State<RouteOptimizationOverlay> createState() =>
      _RouteOptimizationOverlayState();
}

class _RouteOptimizationOverlayState extends State<RouteOptimizationOverlay>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.stop();
      _motion.value = .65;
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: BlockSemantics(
      child: AbsorbPointer(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: ColoredBox(
            color: Theme.of(context).colorScheme.surface.withValues(alpha: .65),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RepaintBoundary(
                          child: AnimatedBuilder(
                            animation: _motion,
                            builder: (_, _) => CustomPaint(
                              key: const Key('route-optimization-animation'),
                              size: const Size(220, 132),
                              painter: _RouteProgressPainter(
                                _motion.value,
                                Theme.of(context).colorScheme.onSurface,
                                RiderBizColors.of(context).finance,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            widget.initialRoute
                                ? '¿Listo para ganar dinero hoy?'
                                : 'Estoy optimizando tu ruta',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (widget.initialRoute) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Estoy optimizando tu ruta',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 15),
                        ),
                        ],
                        const SizedBox(height: 20),
                        if (MediaQuery.disableAnimationsOf(context))
                          const Icon(Icons.hourglass_top_outlined)
                        else
                          const SizedBox(
                            width: 120,
                            child: LinearProgressIndicator(),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _RouteProgressPainter extends CustomPainter {
  const _RouteProgressPainter(this.progress, this.foreground, this.accent);
  final double progress;
  final Color foreground, accent;
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(24, size.height - 28)
      ..cubicTo(
        size.width * .15,
        4,
        size.width * .55,
        size.height + 14,
        size.width * .53,
        48,
      )
      ..cubicTo(size.width * .51, 0, size.width * .85, 8, size.width - 24, 26);
    canvas.drawPath(
      path,
      Paint()
        ..color = foreground.withValues(alpha: .15)
        ..strokeWidth = 8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * math.max(.1, progress)),
      Paint()
        ..color = accent
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    for (final distance in [0.0, .45, 1.0]) {
      final point = metric
          .getTangentForOffset(metric.length * distance)!
          .position;
      canvas.drawCircle(point, 8, Paint()..color = foreground);
      canvas.drawCircle(point, 4, Paint()..color = rbVolt);
    }
    final moving = metric
        .getTangentForOffset(metric.length * progress)!
        .position;
    canvas.drawCircle(moving, 11, Paint()..color = rbVolt);
    canvas.drawCircle(moving, 5, Paint()..color = rbMidnight);
  }

  @override
  bool shouldRepaint(_RouteProgressPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      foreground != oldDelegate.foreground ||
      accent != oldDelegate.accent;
}
