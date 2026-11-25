import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

class OcrLumaStatistics {
  const OcrLumaStatistics({required this.percentile70, required this.samples});
  final int percentile70;
  final int samples;
}

enum OcrFrameVariant { original, localContrast }

/// One variant per newly captured frame. Never creates two OCR observations
/// from two versions of the same captured image.
class OcrVariantSchedule {
  bool _nextEnhanced = false;
  OcrFrameVariant takeNext({required bool enabled}) {
    if (!enabled) {
      return OcrFrameVariant.original;
    }
    final enhanced = _nextEnhanced;
    _nextEnhanced = !_nextEnhanced;
    return enhanced ? OcrFrameVariant.localContrast : OcrFrameVariant.original;
  }

  void reset() => _nextEnhanced = false;
}

abstract final class OcrLumaProcessor {
  static void _validate(Uint8List bytes, int width, int height, int stride) {
    if (width <= 0 ||
        height <= 0 ||
        width.isOdd ||
        height.isOdd ||
        stride != width ||
        width * height > 16777216 ||
        bytes.length < width * height * 3 ~/ 2) {
      throw ArgumentError('Unsupported packed NV21 geometry.');
    }
  }

  /// A small central sample for illumination control, not OCR confidence.
  static OcrLumaStatistics sample(
    Uint8List bytes, {
    required int width,
    required int height,
    required int rowStride,
  }) {
    _validate(bytes, width, height, rowStride);
    final histogram = Uint32List(256);
    final left = width ~/ 5;
    final right = math.max(left + 1, width * 4 ~/ 5);
    final top = height ~/ 5;
    final bottom = math.max(top + 1, height * 4 ~/ 5);
    final stepX = math.max(1, (right - left) ~/ 24);
    final stepY = math.max(1, (bottom - top) ~/ 24);
    var count = 0;
    for (var y = top; y < bottom; y += stepY) {
      for (var x = left; x < right; x += stepX) {
        histogram[bytes[y * rowStride + x]]++;
        count++;
      }
    }
    return OcrLumaStatistics(
      percentile70: _percentile(histogram, count, 70),
      samples: count,
    );
  }

  static int _percentile(Uint32List histogram, int count, int percentile) {
    final target = math.max(1, (count * percentile + 99) ~/ 100);
    var cumulative = 0;
    for (var i = 0; i < histogram.length; i++) {
      cumulative += histogram[i];
      if (cumulative >= target) {
        return i;
      }
    }
    return 255;
  }

  /// Local paper-background normalization plus bounded contrast gain.
  /// This is NOT generative reconstruction, dewarping or sharpening.
  /// Pixels stay in place; VU chroma and any trailing bytes stay identical.
  static Uint8List enhance(
    Uint8List bytes, {
    required int width,
    required int height,
    required int rowStride,
  }) {
    _validate(bytes, width, height, rowStride);
    final result = Uint8List.fromList(bytes);
    final cols = math.min(8, math.max(1, width ~/ 16));
    final rows = math.min(8, math.max(1, height ~/ 16));
    final tables = Uint8List(cols * rows * 256);
    for (var ty = 0; ty < rows; ty++) {
      for (var tx = 0; tx < cols; tx++) {
        final histogram = Uint32List(256);
        final x0 = tx * width ~/ cols;
        final x1 = (tx + 1) * width ~/ cols;
        final y0 = ty * height ~/ rows;
        final y1 = (ty + 1) * height ~/ rows;
        final step = math.max(1, math.min(x1 - x0, y1 - y0) ~/ 16);
        var count = 0;
        for (var y = y0; y < y1; y += step) {
          for (var x = x0; x < x1; x += step) {
            histogram[bytes[y * rowStride + x]]++;
            count++;
          }
        }
        final background = _percentile(histogram, count, 90);
        final offset = (ty * cols + tx) * 256;
        final gain = math.min(2.0, 224.0 / math.max(1, background));
        for (var value = 0; value < 256; value++) {
          // Do not amplify almost-black tiles into apparent document detail.
          final corrected = background < 48
              ? value
              : (background * gain + (value - background) * gain * 1.20)
                    .round()
                    .clamp(0, 255);
          tables[offset + value] = corrected;
        }
      }
    }
    final xLow = Uint8List(width);
    final xHigh = Uint8List(width);
    final xWeight = Uint16List(width);
    for (var x = 0; x < width; x++) {
      final coordinate = ((x + 0.5) * cols / width - 0.5).clamp(
        0.0,
        cols - 1.0,
      );
      final low = coordinate.floor();
      xLow[x] = low;
      xHigh[x] = math.min(cols - 1, low + 1);
      xWeight[x] = ((coordinate - low) * 256).round();
    }
    for (var y = 0; y < height; y++) {
      final coordinate = ((y + 0.5) * rows / height - 0.5).clamp(
        0.0,
        rows - 1.0,
      );
      final low = coordinate.floor();
      final high = math.min(rows - 1, low + 1);
      final weight = ((coordinate - low) * 256).round();
      final topOffset = low * cols * 256;
      final bottomOffset = high * cols * 256;
      final rowOffset = y * rowStride;
      for (var x = 0; x < width; x++) {
        final value = bytes[rowOffset + x];
        final leftOffset = xLow[x] * 256 + value;
        final rightOffset = xHigh[x] * 256 + value;
        final wx = xWeight[x];
        final upper =
            tables[topOffset + leftOffset] * (256 - wx) +
            tables[topOffset + rightOffset] * wx;
        final lower =
            tables[bottomOffset + leftOffset] * (256 - wx) +
            tables[bottomOffset + rightOffset] * wx;
        result[rowOffset + x] =
            (upper * (256 - weight) + lower * weight + 32768) >> 16;
      }
    }
    return result;
  }

  static Future<Uint8List> enhanceOffThread(
    Uint8List bytes, {
    required int width,
    required int height,
    required int rowStride,
  }) {
    final request = _LumaRequest(bytes, width, height, rowStride);
    return Isolate.run(() => _enhanceInWorker(request));
  }
}

class _LumaRequest {
  const _LumaRequest(this.bytes, this.width, this.height, this.stride);
  final Uint8List bytes;
  final int width;
  final int height;
  final int stride;
}

Uint8List _enhanceInWorker(_LumaRequest request) {
  try {
    return OcrLumaProcessor.enhance(
      request.bytes,
      width: request.width,
      height: request.height,
      rowStride: request.stride,
    );
  } finally {
    // This is the worker's copied input, not the UI isolate's camera buffer.
    request.bytes.fillRange(0, request.bytes.length, 0);
  }
}
