import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'vehicle_reference.dart';
import 'zone_load_card.dart';

/// Shared scalable artwork for every reference model; geometry is never stored here.
class VanPainter extends CustomPainter {
  VanPainter(this.zones, this.selected, {this.dark = false, this.cargoOnly = false,
    this.reference = const VehicleReference('ford-custom-l2', 'Ford Transit Custom L2H1',
      3002, 1777, 1392, VehicleReference.fordSource)});
  final List<Map<String, dynamic>> zones;
  final int selected;
  final bool dark, cargoOnly;
  final VehicleReference reference;
  static Rect cargoBounds(Size size) => VehicleReference.presets.first.cargoBounds(size);
  static Rect editorCargoBounds(Size size, VehicleReference reference) => reference.cargoBounds(size);

  /// Scale that fits [width] × [height] text into the box, at most 1.
  static double fitScale(double width, double height, double? maxWidth, double? maxHeight) =>
      math.min(1.0, math.min(maxWidth == null ? 1.0 : math.max(1.0, maxWidth) / math.max(1.0, width),
        maxHeight == null ? 1.0 : math.max(1.0, maxHeight) / math.max(1.0, height)));

  /// RB-RUTA-041 (Danny, 03/12/2026): in a zone at least 1.6 times taller
  /// than wide whose name does not fit across, the name runs upwards along
  /// the zone, larger.
  static bool verticalCaption(double width, double height, double maxWidth, double maxHeight) =>
      maxHeight >= maxWidth * 1.6 &&
      fitScale(width, height, maxHeight, maxWidth) > fitScale(width, height, maxWidth, maxHeight);

  void _caption(Canvas canvas, String label, Offset center, double font, Color color,
      {double? maxWidth, double? maxHeight, bool allowVertical = false}) {
    final text = TextPainter(text: TextSpan(text: label,
      style: TextStyle(fontFamily: 'Poppins', fontSize: font, color: color, fontWeight: FontWeight.w600)),
      textDirection: TextDirection.ltr)..layout();
    final vertical = allowVertical && maxWidth != null && maxHeight != null &&
        verticalCaption(text.width, text.height, maxWidth, maxHeight);
    final scale = vertical
        ? fitScale(text.width, text.height, maxHeight, maxWidth)
        : fitScale(text.width, text.height, maxWidth, maxHeight);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (vertical) canvas.rotate(-math.pi / 2);
    canvas.scale(scale);
    text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
    canvas.restore(); text.dispose();
  }

  void _round(Canvas canvas, Rect rect, Color color, double radius) =>
    canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)), Paint()..color = color);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final floor = reference.cargoBounds(size);
    final bw = floor.width / .82, bh = floor.height / .59;
    final body = Rect.fromLTWH((size.width - bw) / 2, floor.top - bh * .29, bw, bh);
    double x(double value) => body.left + body.width * value;
    double y(double value) => body.top + body.height * value;
    Rect part(double px, double py, double w, double h) =>
      Rect.fromLTWH(x(px), y(py), bw * w, bh * h);
    final shell = RRect.fromRectAndRadius(body.deflate(2), Radius.circular(bw * .17));
    canvas.drawShadow(Path()..addRRect(shell), Colors.black.withValues(alpha: .45), 4, true);
    for (final left in [true, false]) {
      final wx = left ? -.025 : .975;
      for (final wy in [.19, .74]) {
        _round(canvas, part(wx, wy, .05, .12), const Color(0xFF131B25), 3);
      }
      final mirror = part(left ? -.105 : 1.005, .16, .1, .045);
      canvas.drawLine(Offset(left ? x(.01) : x(.99), y(.19)), mirror.center,
        Paint()..color = const Color(0xFF7D8897)..strokeWidth = 3);
      canvas.drawRRect(RRect.fromRectAndRadius(mirror, const Radius.circular(3)), Paint()
        ..shader = const LinearGradient(colors: [Color(0xFFCBD2DD), Color(0xFF647080)])
          .createShader(mirror));
    }
    canvas.drawRRect(shell, Paint()..shader = const LinearGradient(
      colors: [Color(0xFFF4F6FA), Color(0xFFABB5C3), Color(0xFFEEF1F5), Color(0xFFADB7C5)],
      stops: [0, .18, .64, 1]).createShader(body));
    canvas.drawRRect(shell, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2
      ..color = dark ? const Color(0xFFE1E7F0) : const Color(0xFF68778A));
    final hood = RRect.fromRectAndRadius(part(.075, .025, .85, .07), Radius.circular(bw * .10));
    canvas.drawRRect(hood, Paint()..shader = const LinearGradient(begin: Alignment.topCenter,
      end: Alignment.bottomCenter, colors: [Color(0xFFF7F9FC), Color(0xFFCED5DF)])
      .createShader(hood.outerRect));
    final glass = Path()..moveTo(x(.13), y(.10))
      ..quadraticBezierTo(x(.5), y(.075), x(.87), y(.10))
      ..lineTo(x(.82), y(.19))..quadraticBezierTo(x(.5), y(.175), x(.18), y(.19))..close();
    canvas.drawPath(glass, Paint()..shader = const LinearGradient(begin: Alignment.topCenter,
      end: Alignment.bottomCenter, colors: [Color(0xFF4A586B), Color(0xFF253140)])
      .createShader(part(.13, .09, .74, .11)));
    canvas.drawPath(glass, Paint()..color = const Color(0xFF69788D)..style = PaintingStyle.stroke..strokeWidth = 1);
    _round(canvas, part(.10, .192, .80, .1), const Color(0xFF303D4D), 5);
    for (final sx in [.22, .62]) {
      _round(canvas, part(sx, .225, .19, .062), const Color(0xFF7F8B9B), 4);
      _round(canvas, part(sx + .025, .215, .14, .018), const Color(0xFFB0B8C4), 2);
    }
    final wheelCenter = Offset(x(.29), y(.21)), radius = bw * .048;
    canvas.drawCircle(wheelCenter, radius, Paint()..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, bw * .013)..color = const Color(0xFF1C2735));
    canvas.drawLine(wheelCenter, wheelCenter + Offset(radius * .7, radius * .6),
      Paint()..strokeWidth = 1.5..color = const Color(0xFF1C2735));
    _caption(canvas, 'CABINA', Offset(x(.5), y(.137)), math.min(11.0, bw * .06), Colors.white,
      maxWidth: bw * .6);
    final floorShape = RRect.fromRectAndRadius(floor, const Radius.circular(5));
    canvas.drawRRect(floorShape, Paint()..shader = const LinearGradient(begin: Alignment.topLeft,
      end: Alignment.bottomRight, colors: [Color(0xFF2F3A48), Color(0xFF202A37), Color(0xFF34404D)])
      .createShader(floor));
    final aisleWidth = floor.width * (450 / reference.widthMm);
    final aisle = Rect.fromCenter(center: floor.center, width: aisleWidth, height: floor.height);
    canvas.save(); canvas.clipRRect(floorShape);
    final dashPaint = Paint()..color = const Color(0xFFD3DCE6)..strokeWidth = 1;
    for (final edge in [aisle.left, aisle.right]) {
      for (var top = floor.top + 5; top < floor.bottom - 3; top += 12) {
        canvas.drawLine(Offset(edge, top), Offset(edge, math.min(top + 7, floor.bottom)), dashPaint);
      }
    }
    for (final (index, zone) in zones.indexed) {
      final rect = Rect.fromLTWH(floor.left + (zone['x'] as num) * floor.width,
        floor.top + (zone['y'] as num) * floor.height,
        (zone['w'] as num) * floor.width, (zone['h'] as num) * floor.height);
      final color = Color(zone['color'] as int);
      final shape = RRect.fromRectAndRadius(rect, const Radius.circular(6));
      canvas.drawRRect(shape, Paint()..color = color);
      canvas.drawRRect(shape, Paint()..style = PaintingStyle.stroke..strokeWidth = .7
        ..color = Colors.white.withValues(alpha: .25));
      if (index == selected) {
        canvas.drawRRect(shape, Paint()..style = PaintingStyle.stroke..strokeWidth = 2
          ..color = Colors.white);
        for (final point in [rect.topLeft, rect.topRight, rect.bottomLeft, rect.bottomRight]) {
          final handle = Rect.fromCenter(center: point, width: 7, height: 7);
          _round(canvas, handle.inflate(.5), const Color(0xFF536273), 2);
          _round(canvas, handle, Colors.white, 2);
        }
      }
      _caption(canvas, '${zone['label']}', rect.center, 20,
        ZoneLoadCard.foregroundOn(color, const Color(0xFF202A37)),
        maxWidth: math.max(1.0, rect.width - 8), maxHeight: math.max(1.0, rect.height - 8),
        allowVertical: true);
    }
    canvas.restore();
    _caption(canvas, 'PASILLO', floor.center, 8, const Color(0xFFE8EEF5), maxWidth: aisleWidth - 3);
    final doors = part(.085, .895, .83, .07);
    canvas.drawRRect(RRect.fromRectAndRadius(doors, const Radius.circular(4)), Paint()
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0xFFDCE2EB), Color(0xFF8592A3)]).createShader(doors));
    canvas.drawLine(Offset(x(.5), y(.895)), Offset(x(.5), y(.958)),
      Paint()..color = const Color(0xFF475566)..strokeWidth = 1.5);
    _round(canvas, part(.075, .967, .85, .018), const Color(0xFF263343), 3);
    for (final tx in [.045, .91]) {
      _round(canvas, part(tx, .925, .045, .037), const Color(0xFFE84F58), 2);
    }
    _caption(canvas, 'PUERTAS TRASERAS', Offset(x(.5), y(.945)), math.min(9.0, bw * .048),
      const Color(0xFF233143), maxWidth: bw * .78);
  }

  @override
  bool shouldRepaint(covariant VanPainter oldDelegate) => true;
}
