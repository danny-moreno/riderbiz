import 'package:flutter/material.dart';

import 'guided_recipient_geometry.dart';

class GuidedRecipientOverlay extends StatelessWidget {
  const GuidedRecipientOverlay({required this.geometry, this.amazonSelected = false, super.key});
  final GuidedRecipientGeometry geometry;
  final bool amazonSelected;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(children: [
      Positioned.fill(child: CustomPaint(
        key: const Key('guided-recipient-frame'),
        painter: _GuidePainter(geometry.frame),
      )),
      Positioned(left: geometry.frame.left, width: geometry.frame.width,
        top: geometry.frame.bottom + 8,
        child: DecoratedBox(
          decoration: BoxDecoration(color: const Color(0xE6030D2C),
              borderRadius: BorderRadius.circular(8)),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Encuadra los datos del destinatario dentro del recuadro',
                key: Key('guided-recipient-instruction'),
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 12)),
              const SizedBox(height: 2),
              Text(amazonSelected ? 'Incluye el código 2D a la izquierda del nombre' : 'Acerca el móvil si la letra es pequeña',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 11)),
            ]),
          ),
        ),
      ),
    ]),
  );
}

class _GuidePainter extends CustomPainter {
  const _GuidePainter(this.frame);
  final Rect frame;
  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(frame, const Radius.circular(8));
    final mask = Path()..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)..addRRect(shape);
    canvas.drawPath(mask, Paint()..color = const Color(0x28000000));
    canvas.drawRRect(shape, Paint()..color = const Color(0xFF22C8B7)
      ..style = PaintingStyle.stroke..strokeWidth = 2);
  }
  @override
  bool shouldRepaint(_GuidePainter oldDelegate) => oldDelegate.frame != frame;
}
