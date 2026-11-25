import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'ocr_fast_input.dart';
import 'ocr_image_quality.dart';
import 'ocr_small_text_policy.dart';

class OcrSmallTextInput {
  const OcrSmallTextInput(this.bytes, this.width, this.height, this.rotation);
  final Uint8List bytes;
  final int width, height, rotation;
  void clear() => bytes.fillRange(0, bytes.length, 0);

  static Future<OcrSmallTextInput> prepareOffThread(
    Uint8List bytes, {
    required int width,
    required int height,
    required int rowStride,
    required int rotation,
    required OcrSmallTextView view,
    required bool enhance,
  }) => Isolate.run(() {
    try {
      return prepare(
        bytes,
        width: width,
        height: height,
        rowStride: rowStride,
        rotation: rotation,
        view: view,
        enhance: enhance,
      );
    } finally {
      // The worker owns a copied buffer; the caller retains its camera frame.
      bytes.fillRange(0, bytes.length, 0);
    }
  });

  static OcrSmallTextInput prepare(
    Uint8List bytes, {
    required int width,
    required int height,
    required int rowStride,
    required int rotation,
    required OcrSmallTextView view,
    required bool enhance,
  }) {
    if (width < 2 ||
        height < 2 ||
        width.isOdd ||
        height.isOdd ||
        rowStride != width ||
        width * height > 16777216 ||
        bytes.length < width * height * 3 ~/ 2 ||
        !const [0, 90, 180, 270].contains(rotation)) {
      throw ArgumentError('Unsupported packed NV21 small-text input.');
    }
    if (view == OcrSmallTextView.overview) {
      final input = OcrFastInput.prepare(
        bytes,
        width: width,
        height: height,
        rowStride: rowStride,
        detail: false,
        enhance: enhance,
      );
      return OcrSmallTextInput(
        input.bytes,
        input.width,
        input.height,
        rotation,
      );
    }
    // Limit native detail to the 1080 profile, never enlarge small source text.
    if (math.max(width, height) > 1920) {
      throw ArgumentError('Native detail exceeds the capture budget.');
    }
    final top = view == OcrSmallTextView.lower ? .28 : 0.0;
    final bottom = view == OcrSmallTextView.upper ? .72 : 1.0;
    final bounds = switch (rotation) {
      90 => (top * width, 0.0, bottom * width, height.toDouble()),
      180 => (0.0, (1 - bottom) * height, width.toDouble(), (1 - top) * height),
      270 => ((1 - bottom) * width, 0.0, (1 - top) * width, height.toDouble()),
      _ => (0.0, top * height, width.toDouble(), bottom * height),
    };
    // NV21 crops must start and end at chroma-pair boundaries. Expand outward.
    final x0 = (bounds.$1.floor() ~/ 2 * 2).clamp(0, width - 2);
    final y0 = (bounds.$2.floor() ~/ 2 * 2).clamp(0, height - 2);
    final x1 = ((bounds.$3.ceil() + 1) ~/ 2 * 2).clamp(x0 + 2, width);
    final y1 = ((bounds.$4.ceil() + 1) ~/ 2 * 2).clamp(y0 + 2, height);
    final outWidth = x1 - x0, outHeight = y1 - y0;
    final output = Uint8List(outWidth * outHeight * 3 ~/ 2);
    for (var y = 0; y < outHeight; y++) {
      final offset = (y + y0) * width + x0;
      output.setRange(y * outWidth, (y + 1) * outWidth, bytes, offset);
    }
    final chromaStart = width * height + (y0 ~/ 2) * width + x0;
    for (var y = 0; y < outHeight ~/ 2; y++) {
      final target = outWidth * outHeight + y * outWidth;
      output.setRange(
        target,
        target + outWidth,
        bytes,
        chromaStart + y * width,
      );
    }
    if (!enhance) {
      return OcrSmallTextInput(output, outWidth, outHeight, rotation);
    }
    try {
      return OcrSmallTextInput(
        OcrLumaProcessor.enhance(
          output,
          width: outWidth,
          height: outHeight,
          rowStride: outWidth,
        ),
        outWidth,
        outHeight,
        rotation,
      );
    } finally {
      output.fillRange(0, output.length, 0);
    }
  }
}
