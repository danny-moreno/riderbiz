// RB-RUTA-041 (approved by Danny, 03/12/2026): names of long, narrow zones
// run vertically along the zone, so they read larger.
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/vehicle_illustration.dart';

void main() {
  test('a long name in a tall, narrow zone goes vertical and reads larger', () {
    // «estantería» at 20 px is about 110 × 28 px; the zone leaves 40 × 230 px.
    expect(VanPainter.verticalCaption(110, 28, 40, 230), isTrue);
    final across = VanPainter.fitScale(110, 28, 40, 230);
    final along = VanPainter.fitScale(110, 28, 230, 40);
    expect(along, greaterThan(across * 2));
  });

  test('short names, square or wide zones stay horizontal', () {
    expect(VanPainter.verticalCaption(30, 28, 40, 230), isFalse); // «B2» fits across
    expect(VanPainter.verticalCaption(110, 28, 120, 150), isFalse); // not 1.6 times taller
    expect(VanPainter.verticalCaption(110, 28, 230, 40), isFalse); // wide zone
  });
}
