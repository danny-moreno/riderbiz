import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'ocr_image_quality.dart';

/// Two smaller, fresh images followed by one image at capture resolution.
/// A detail attempt is never replaced by a second version of an old image.
class OcrInputSchedule {
  int _attempt = 0;

  bool takeDetail({required bool enabled}) {
    if (!enabled) {
      return true;
    }
    _attempt++;
    return _attempt % 3 == 0;
  }

  void reset() => _attempt = 0;
}

class OcrPreparedInput {
  const OcrPreparedInput(this.bytes, this.width, this.height);
  final Uint8List bytes;
  final int width;
  final int height;
}

/// Packed NV21 only. Resizes the complete image, never crops the operator or
/// address. Y, V and U are interpolated independently; rotation is unchanged.
abstract final class OcrFastInput {
  static const fastLongEdge = 1280;

  static Future<OcrPreparedInput> prepareOffThread(
    Uint8List bytes, {
    required int width,
    required int height,
    required int rowStride,
    required bool detail,
    required bool enhance,
  }) {
    final request = _InputRequest(
      bytes,
      width,
      height,
      rowStride,
      detail,
      enhance,
    );
    return Isolate.run(() => _prepareInputInWorker(request));
  }

  static OcrPreparedInput prepare(
    Uint8List bytes, {
    required int width,
    required int height,
    required int rowStride,
    required bool detail,
    required bool enhance,
  }) {
    if (width <= 0 ||
        height <= 0 ||
        width.isOdd ||
        height.isOdd ||
        rowStride != width ||
        width * height > 16777216 ||
        bytes.length < width * height * 3 ~/ 2) {
      throw ArgumentError('Unsupported packed NV21 geometry.');
    }
    final longest = math.max(width, height);
    final scale = detail || longest <= fastLongEdge
        ? 1.0
        : fastLongEdge / longest;
    final outWidth = math.max(2, (width * scale).floor() ~/ 2 * 2);
    final outHeight = math.max(2, (height * scale).floor() ~/ 2 * 2);
    final resized = outWidth != width || outHeight != height;
    final output = resized
        ? Uint8List(outWidth * outHeight * 3 ~/ 2)
        : Uint8List.fromList(bytes);
    if (resized) {
      _resizePlane(
        bytes,
        output,
        width,
        height,
        outWidth,
        outHeight,
        sourceOffset: 0,
        outputOffset: 0,
        channels: 1,
      );
      _resizePlane(
        bytes,
        output,
        width ~/ 2,
        height ~/ 2,
        outWidth ~/ 2,
        outHeight ~/ 2,
        sourceOffset: width * height,
        outputOffset: outWidth * outHeight,
        channels: 2,
      );
    }
    if (!enhance) {
      return OcrPreparedInput(output, outWidth, outHeight);
    }
    try {
      return OcrPreparedInput(
        OcrLumaProcessor.enhance(
          output,
          width: outWidth,
          height: outHeight,
          rowStride: outWidth,
        ),
        outWidth,
        outHeight,
      );
    } finally {
      output.fillRange(0, output.length, 0);
    }
  }

  static void _resizePlane(
    Uint8List source,
    Uint8List output,
    int width,
    int height,
    int outWidth,
    int outHeight, {
    required int sourceOffset,
    required int outputOffset,
    required int channels,
  }) {
    final left = Int32List(outWidth);
    final right = Int32List(outWidth);
    final weightX = Int32List(outWidth);
    for (var x = 0; x < outWidth; x++) {
      final position = ((x + 0.5) * width / outWidth - 0.5).clamp(
        0.0,
        width - 1.0,
      );
      final lower = position.floor();
      left[x] = lower * channels;
      right[x] = math.min(lower + 1, width - 1) * channels;
      weightX[x] = ((position - lower) * 256).round();
    }
    for (var y = 0; y < outHeight; y++) {
      final position = ((y + 0.5) * height / outHeight - 0.5).clamp(
        0.0,
        height - 1.0,
      );
      final lower = position.floor();
      final wy = ((position - lower) * 256).round();
      final upperRow = sourceOffset + lower * width * channels;
      final lowerRow =
          sourceOffset + math.min(lower + 1, height - 1) * width * channels;
      var destination = outputOffset + y * outWidth * channels;
      for (var x = 0; x < outWidth; x++) {
        final wx = weightX[x];
        for (var channel = 0; channel < channels; channel++) {
          final upper =
              source[upperRow + left[x] + channel] * (256 - wx) +
              source[upperRow + right[x] + channel] * wx;
          final lowerValue =
              source[lowerRow + left[x] + channel] * (256 - wx) +
              source[lowerRow + right[x] + channel] * wx;
          output[destination++] =
              (upper * (256 - wy) + lowerValue * wy + 32768) >> 16;
        }
      }
    }
  }
}

class _InputRequest {
  const _InputRequest(
    this.bytes,
    this.width,
    this.height,
    this.stride,
    this.detail,
    this.enhance,
  );
  final Uint8List bytes;
  final int width;
  final int height;
  final int stride;
  final bool detail;
  final bool enhance;
}

OcrPreparedInput _prepareInputInWorker(_InputRequest request) {
  try {
    return OcrFastInput.prepare(
      request.bytes,
      width: request.width,
      height: request.height,
      rowStride: request.stride,
      detail: request.detail,
      enhance: request.enhance,
    );
  } finally {
    // Isolate.run owns a copied input, not the camera/UI buffer.
    request.bytes.fillRange(0, request.bytes.length, 0);
  }
}
