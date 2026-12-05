// Seguimiento de los contornos al mover el teléfono (Danny, 01/12/2026).
// Synthetic texture only.
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_models/label_model.dart';
import 'package:riderbiz_mobile/features/label_ocr/box_motion_tracker.dart';

/// A raw (sensor) luma plane with a random texture moved by (sx, sy) raw pixels.
Uint8List _frame(int w, int h, int sx, int sy) {
  final rnd = Random(7);
  final big = List.generate((h + 200) ~/ 8, (_) => List.generate((w + 200) ~/ 8, (_) => rnd.nextInt(256)));
  final out = Uint8List(w * h * 3 ~/ 2);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      out[y * w + x] = big[(y - sy + 100) ~/ 8][(x - sx + 100) ~/ 8];
    }
  }
  return out;
}

void main() {
  const region = LabelRegion(.06, .36, .88, .28);

  test('a still label does not move the outlines', () {
    final t = BoxMotionTracker();
    final a = t.track(_frame(640, 480, 0, 0), width: 640, height: 480, rowStride: 640, rotation: 0, region: region);
    t.track(_frame(640, 480, 0, 0), width: 640, height: 480, rowStride: 640, rotation: 0, region: region);
    final (dx, dy) = t.shiftSince(a);
    expect(dx.abs() + dy.abs(), lessThan(.001));
  });

  test('the outlines follow the label when the picture moves', () {
    final t = BoxMotionTracker();
    final a = t.track(_frame(640, 480, 0, 0), width: 640, height: 480, rowStride: 640, rotation: 0, region: region);
    for (var i = 1; i <= 4; i++) {
      t.track(_frame(640, 480, 8 * i, 4 * i), width: 640, height: 480, rowStride: 640, rotation: 0, region: region);
    }
    final (dx, dy) = t.shiftSince(a);
    expect(dx, closeTo(32 / 640, 12 / 640));
    expect(dy, closeTo(16 / 480, 10 / 480));
  });

  test('portrait camera (rotation 90): a raw shift down is a shift left on screen', () {
    final t = BoxMotionTracker();
    final a = t.track(_frame(640, 480, 0, 0), width: 640, height: 480, rowStride: 640, rotation: 90, region: region);
    for (var i = 1; i <= 3; i++) {
      t.track(_frame(640, 480, 0, 8 * i), width: 640, height: 480, rowStride: 640, rotation: 90, region: region);
    }
    final (dx, dy) = t.shiftSince(a);
    // Upright x = height - 1 - raw y: raw +24 px is upright -24 px of 480.
    expect(dx, closeTo(-24 / 480, 10 / 480));
    expect(dy.abs(), lessThan(8 / 640));
  });

  test('an old frame no longer known gives no shift', () {
    final t = BoxMotionTracker();
    expect(t.shiftSince(999), (0.0, 0.0));
  });
}
