import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import '../label_ocr/ocr_image_quality.dart';
import 'label_model.dart';

class TemplateNv21Input {
  const TemplateNv21Input(this.bytes, this.width, this.height, this.rotation);
  final Uint8List bytes;
  final int width, height, rotation;
  void clear() => bytes.fillRange(0, bytes.length, 0);
  static Future<TemplateNv21Input> prepareOffThread(
    Uint8List bytes, {
    required int width,
    required int height,
    required int rotation,
    required LabelRegion region,
    required bool enhance,
  }) => Isolate.run(() {
    try {
      return prepare(
        bytes,
        width: width,
        height: height,
        rotation: rotation,
        region: region,
        enhance: enhance,
      );
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  });
  static TemplateNv21Input prepare(
    Uint8List bytes, {
    required int width,
    required int height,
    required int rotation,
    required LabelRegion region,
    bool enhance = false,
  }) {
    if (!region.valid ||
        width < 2 ||
        height < 2 ||
        width.isOdd ||
        height.isOdd ||
        math.max(width, height) > 1920 ||
        bytes.length < width * height * 3 ~/ 2 ||
        ![0, 90, 180, 270].contains(rotation)) {
      throw ArgumentError('Invalid template crop.');
    }
    final r = region;
    final bounds = switch (rotation) {
      90 => (
        r.y * width,
        (1 - r.right) * height,
        r.bottom * width,
        (1 - r.x) * height,
      ),
      180 => (
        (1 - r.right) * width,
        (1 - r.bottom) * height,
        (1 - r.x) * width,
        (1 - r.y) * height,
      ),
      270 => (
        (1 - r.bottom) * width,
        r.x * height,
        (1 - r.y) * width,
        r.right * height,
      ),
      _ => (r.x * width, r.y * height, r.right * width, r.bottom * height),
    };
    final x0 = (bounds.$1.floor() ~/ 2 * 2).clamp(0, width - 2),
        y0 = (bounds.$2.floor() ~/ 2 * 2).clamp(0, height - 2);
    final x1 = ((bounds.$3.ceil() + 1) ~/ 2 * 2).clamp(x0 + 2, width),
        y1 = ((bounds.$4.ceil() + 1) ~/ 2 * 2).clamp(y0 + 2, height);
    final w = x1 - x0, h = y1 - y0, out = Uint8List(w * h * 3 ~/ 2);
    for (var y = 0; y < h; y++) {
      out.setRange(y * w, (y + 1) * w, bytes, (y + y0) * width + x0);
    }
    for (var y = 0; y < h ~/ 2; y++) {
      out.setRange(
        w * h + y * w,
        w * h + (y + 1) * w,
        bytes,
        width * height + (y + y0 ~/ 2) * width + x0,
      );
    }
    if (!enhance) return TemplateNv21Input(out, w, h, rotation);
    try {
      return TemplateNv21Input(
        OcrLumaProcessor.enhance(out, width: w, height: h, rowStride: w),
        w,
        h,
        rotation,
      );
    } finally {
      out.fillRange(0, out.length, 0);
    }
  }
}
