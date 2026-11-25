import 'dart:math' as math;

import 'label_ocr_session.dart';

/// Keeps one owned NV21 frame from at most three candidates.
/// Local luminance contrast ranks candidates; it does not certify readability.
class OcrFrameSelectionWindow {
  static const maxSamples = 3;
  LabelOcrFrame? _best;
  double _bestScore = -1;
  int _samples = 0;

  bool get canAcceptFrame => _samples < maxSamples;
  int get sampleCount => _samples;

  bool matchesGeometry({
    required int width,
    required int height,
    required int rotation,
  }) {
    final best = _best;
    return best == null ||
        best.width == width &&
            best.height == height &&
            best.rotation == rotation;
  }

  /// Ownership is transferred even when this candidate is discarded.
  void offer(LabelOcrFrame frame) {
    if (!matchesGeometry(
      width: frame.width,
      height: frame.height,
      rotation: frame.rotation,
    )) {
      clear();
    }
    if (!canAcceptFrame || frame.format != LabelFrameFormat.nv21) {
      frame.clear();
      return;
    }
    _samples++;
    final score = _score(frame);
    if (_best == null || score > _bestScore) {
      _best?.clear();
      _best = frame;
      _bestScore = score;
    } else {
      frame.clear();
    }
  }

  double _score(LabelOcrFrame frame) {
    final stride = frame.bytesPerRow;
    if (frame.width < 3 ||
        frame.height < 3 ||
        stride < frame.width ||
        stride * frame.height > frame.bytes.length) {
      return 0;
    }
    final step = math.max(2, math.min(frame.width, frame.height) ~/ 64);
    var total = 0;
    var samples = 0;
    for (var y = 1; y < frame.height - 1; y += step) {
      final row = y * stride;
      for (var x = 1; x < frame.width - 1; x += step) {
        final index = row + x;
        total +=
            (4 * frame.bytes[index] -
                    frame.bytes[index - 1] -
                    frame.bytes[index + 1] -
                    frame.bytes[index - stride] -
                    frame.bytes[index + stride])
                .abs();
        samples++;
      }
    }
    return samples == 0 ? 0 : total / samples;
  }

  /// Transfers the chosen frame without wiping it. The consumer must clear it.
  LabelOcrFrame? takeBest() {
    final result = _best;
    _best = null;
    _samples = 0;
    _bestScore = -1;
    return result;
  }

  void clear() {
    _best?.clear();
    _best = null;
    _samples = 0;
    _bestScore = -1;
  }
}
