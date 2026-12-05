import 'package:flutter/material.dart';

import 'riderbiz_motion.dart';
import 'text_tracking.dart';

/// Thin outlines over the text being read (Danny, 01/12/2026): street and
/// postcode in lime, the street in amber while a word of it is in doubt, the
/// carrier mark in aqua. No fill, so nothing on the label is hidden.
class TextTrackingPainter extends CustomPainter {
  TextTrackingPainter(this.marks, {this.streetInDoubt = false, this.shiftSince, super.repaint});
  final List<TextMark> marks;
  final bool streetInDoubt;

  /// How far the label moved since the frame a mark was read on (normalized),
  /// so the outline follows the text between OCR frames.
  final (double, double) Function(int frame)? shiftSince;

  static const amber = Color(0xFFFFB020);

  static Color colorOf(TextMarkKind kind, {bool streetInDoubt = false}) => switch (kind) {
        TextMarkKind.street => streetInDoubt ? amber : RiderBizMotion.volt,
        TextMarkKind.place => RiderBizMotion.volt,
        TextMarkKind.operator => RiderBizMotion.aqua,
      };

  @override
  void paint(Canvas canvas, Size size) {
    for (final m in marks) {
      final (dx, dy) = shiftSince?.call(m.frame) ?? (0.0, 0.0);
      final r = Rect.fromLTRB((m.rect.left + dx) * size.width, (m.rect.top + dy) * size.height,
          (m.rect.right + dx) * size.width, (m.rect.bottom + dy) * size.height).inflate(3);
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)), Paint()
        ..color = colorOf(m.kind, streetInDoubt: streetInDoubt)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(TextTrackingPainter old) =>
      !identical(old.marks, marks) || old.streetInDoubt != streetInDoubt;
}

/// «Dirección · CP · Operador»: each dot lights up when that part is read,
/// so the rider sees what is missing before the package is saved.
class ReadingDots extends StatelessWidget {
  const ReadingDots({super.key, required this.address, required this.postcode, required this.operator});
  final bool address, postcode, operator;

  @override
  Widget build(BuildContext context) {
    Widget dot(String label, bool on) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 10, height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? RiderBizMotion.volt : Colors.transparent,
                border: Border.all(color: on ? RiderBizMotion.volt : Colors.white70, width: 1.5),
              ),
            ),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(color: on ? Colors.white : Colors.white70,
                fontSize: 12, fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
          ]),
        );
    return IgnorePointer(
      child: Semantics(
        label: 'Dirección ${address ? 'leída' : 'pendiente'}, CP ${postcode ? 'leído' : 'pendiente'}, '
            'operador ${operator ? 'leído' : 'pendiente'}',
        excludeSemantics: true,
        child: DecoratedBox(
          key: const ValueKey('reading-dots'),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: .6), borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              dot('Dirección', address), dot('CP', postcode), dot('Operador', operator),
            ]),
          ),
        ),
      ),
    );
  }
}
