import 'package:flutter/material.dart';

/// RiderBiz approved identity v1.3.2. Semantic red is reserved for errors.
abstract final class RiderBizMotion {
  static const midnight = Color(0xFF102D33);
  static const volt = Color(0xFFB9F227);
  static const aqua = Color(0xFF22C8B7);
  static const cloud = Color(0xFFF6F8F7);
  static const graphite = Color(0xFF172125);
  static const error = Color(0xFFB3261E);
  static const enter = Duration(milliseconds: 180);
  static const countChange = Duration(milliseconds: 160);
  static const settle = Curves.easeOutCubic;
}

/// Animates only when the accepted count changes, never on OCR frame updates.
class RiderBizAnimatedCount extends StatelessWidget {
  const RiderBizAnimatedCount({super.key, required this.value});
  final int value;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      '$value',
      key: ValueKey(value),
      style: const TextStyle(
        color: RiderBizMotion.volt,
        fontSize: 26,
        fontWeight: FontWeight.bold,
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return text;
    return RepaintBoundary(
      child: AnimatedSwitcher(
        duration: RiderBizMotion.countChange,
        switchInCurve: RiderBizMotion.settle,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.18),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: text,
      ),
    );
  }
}

/// A stable status: no perpetual pulse, shimmer, OCR progress simulation or
/// repeated animation when the parser's per-frame diagnostics change.
class RiderBizSearchingFeedback extends StatelessWidget {
  const RiderBizSearchingFeedback({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: DecoratedBox(
        key: const ValueKey('label-searching-feedback'),
        decoration: BoxDecoration(
          color: RiderBizMotion.midnight,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: RiderBizMotion.aqua, width: 1),
        ),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Icon(
                Icons.center_focus_strong_rounded,
                color: RiderBizMotion.aqua,
                size: 24,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BUSCANDO ETIQUETA',
                      style: TextStyle(
                        color: RiderBizMotion.cloud,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Mantén la etiqueta visible hasta «LEÍDO».',
                      style: TextStyle(
                        color: RiderBizMotion.cloud,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Decoration only. Completion is driven by an accepted label, never by OCR
/// attempts or elapsed scanning time. No image asset or external runtime.
class RiderBizCheckPainter extends CustomPainter {
  const RiderBizCheckPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.25, size.height * 0.51)
      ..lineTo(size.width * 0.43, size.height * 0.68)
      ..lineTo(size.width * 0.76, size.height * 0.32);
    final metric = path.computeMetrics().first;
    final paint = Paint()
      ..color = RiderBizMotion.midnight
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress.clamp(0.0, 1.0)),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant RiderBizCheckPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
