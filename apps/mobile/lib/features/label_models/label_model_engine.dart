import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import '../operator_identification/visual_logo_detector.dart';
import 'label_model.dart';

class LabelModelMatch {
  const LabelModelMatch(this.model, this.bounds, this.score);
  final LearnedLabelModel model;
  final LabelRegion bounds;

  /// Similarity, not a calibrated probability or a verified carrier identity.
  final double score;
}

abstract final class LabelModelEngine {
  static Future<LabelModelMatch?> matchOffThread(
    LogoLumaImage image,
    List<LearnedLabelModel> models,
  ) => Isolate.run(() {
    try {
      return match(image, models);
    } finally {
      image.clear();
    }
  });
  static List<LabelRegion> locate(LogoLumaImage image) {
    final w = image.width, h = image.height, b = image.bytes;
    if (w < 16 || h < 16 || w > 480 || h > 480 || b.length != w * h) return [];
    final histogram = List.filled(256, 0);
    for (final v in b) {
      histogram[v]++;
    }
    int quantile(double q) {
      var total = 0;
      for (var v = 0; v < 256; v++) {
        total += histogram[v];
        if (total >= b.length * q) return v;
      }
      return 255;
    }

    final low = quantile(.05), high = quantile(.9);
    if (high - low < 45) return [];
    final threshold = (low + (high - low) * .58).round();
    final visited = Uint8List(b.length), queue = Uint32List(b.length);
    final found = <(int, LabelRegion)>[];
    for (var i = 0; i < b.length; i++) {
      if (visited[i] != 0 || b[i] < threshold) continue;
      var head = 0, tail = 1;
      queue[0] = i;
      visited[i] = 1;
      var x0 = w, y0 = h, x1 = 0, y1 = 0;
      while (head < tail) {
        final p = queue[head++], x = p % w, y = p ~/ w;
        x0 = math.min(x0, x);
        y0 = math.min(y0, y);
        x1 = math.max(x1, x);
        y1 = math.max(y1, y);
        void add(int n) {
          if (visited[n] == 0 && b[n] >= threshold) {
            visited[n] = 1;
            queue[tail++] = n;
          }
        }

        if (x > 0) add(p - 1);
        if (x + 1 < w) add(p + 1);
        if (y > 0) add(p - w);
        if (y + 1 < h) add(p + w);
      }
      final area = (x1 - x0 + 1) * (y1 - y0 + 1);
      // A cut-off label or a white backdrop cannot safely locate its fields.
      if (area < b.length * .12 ||
          area > b.length * .96 ||
          tail < area * .45 ||
          x0 == 0 ||
          y0 == 0 ||
          x1 == w - 1 ||
          y1 == h - 1) {
        continue;
      }
      final region = LabelRegion(
        x0 / w,
        y0 / h,
        (x1 - x0 + 1) / w,
        (y1 - y0 + 1) / h,
      );
      if (region.valid) found.add((area, region));
    }
    found.sort((a, b) => b.$1.compareTo(a.$1));
    return found.take(3).map((f) => f.$2).toList();
  }

  static Uint8List signature(
    LogoLumaImage image,
    LabelRegion bounds,
    LabelRegion privateArea, {
    List<LabelRegion> ignored = const [],
  }) {
    if (!bounds.valid ||
        image.bytes.length != image.width * image.height ||
        image.width < 16 ||
        image.height < 16 ||
        image.width > 480 ||
        image.height > 480) {
      throw ArgumentError('Invalid teaching image.');
    }
    final samples = Uint8List(LearnedLabelModel.signatureSize * 9);
    for (var y = 0; y < LearnedLabelModel.rows; y++) {
      for (var x = 0; x < LearnedLabelModel.columns; x++) {
        for (var dy = 0; dy < 3; dy++) {
          for (var dx = 0; dx < 3; dx++) {
            final u = (x + (dx + .5) / 3) / LearnedLabelModel.columns,
                v = (y + (dy + .5) / 3) / LearnedLabelModel.rows;
            final sx = ((bounds.x + u * bounds.width) * image.width)
                .floor()
                .clamp(0, image.width - 1);
            final sy = ((bounds.y + v * bounds.height) * image.height)
                .floor()
                .clamp(0, image.height - 1);
            samples[(y * LearnedLabelModel.columns + x) * 9 + dy * 3 + dx] =
                image.bytes[sy * image.width + sx];
          }
        }
      }
    }
    final hiddenCells = List<bool>.generate(LearnedLabelModel.signatureSize, (
      i,
    ) {
      final cell = LabelRegion(
        (i % LearnedLabelModel.columns) / LearnedLabelModel.columns,
        (i ~/ LearnedLabelModel.columns) / LearnedLabelModel.rows,
        1 / LearnedLabelModel.columns,
        1 / LearnedLabelModel.rows,
      );
      return privateArea.intersects(cell) ||
          ignored.any((r) => r.intersects(cell));
    });
    final sorted = [
      for (var i = 0; i < samples.length; i++)
        if (!hiddenCells[i ~/ 9]) samples[i],
    ]..sort();
    if (sorted.isEmpty) return Uint8List(LearnedLabelModel.signatureSize);
    final low = sorted[(sorted.length * .05).floor()],
        high = sorted[(sorted.length * .9).floor()];
    if (high - low < 35) return Uint8List(LearnedLabelModel.signatureSize);
    final threshold = low + (high - low) * .55,
        result = Uint8List(LearnedLabelModel.signatureSize);
    for (var y = 0; y < LearnedLabelModel.rows; y++) {
      for (var x = 0; x < LearnedLabelModel.columns; x++) {
        if (hiddenCells[y * LearnedLabelModel.columns + x]) {
          continue;
        }
        final i = y * LearnedLabelModel.columns + x;
        var ink = 0;
        for (var k = 0; k < 9; k++) {
          if (samples[i * 9 + k] < threshold) ink++;
        }
        result[i] = (ink * 255 / 9).round();
      }
    }
    samples.fillRange(0, samples.length, 0);
    return result;
  }

  static LabelModelMatch? match(
    LogoLumaImage image,
    List<LearnedLabelModel> models,
  ) {
    LabelModelStore.validateList(models);
    if (models.isEmpty) return null;
    final hits = <LabelModelMatch>[];
    for (final bounds in locate(image)) {
      final aspect =
          bounds.width * image.width / (bounds.height * image.height);
      for (final model in models) {
        if ((aspect / model.aspect - 1).abs() > .12) continue;
        final observed = signature(
          image,
          bounds,
          model.delivery,
          ignored: model.masks.skip(1).toList(),
        );
        var difference = 0, total = 0;
        for (var i = 0; i < observed.length; i++) {
          difference += (observed[i] - model.signature[i]).abs();
          total += math.max(observed[i], model.signature[i]);
        }
        final score = total < 600 ? 0.0 : 1 - difference / total;
        if (score >= .90) hits.add(LabelModelMatch(model, bounds, score));
      }
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    if (hits.isEmpty) return null;
    // Competing models/labels, even for the same brand, cannot select a crop.
    if (hits.length > 1 && hits.first.score - hits[1].score < .08) return null;
    return hits.first;
  }
}

class LabelModelTracker {
  String? _id;
  int? _at;
  LabelRegion? _bounds;
  int _guided = 0;
  LabelModelMatch? take(LabelModelMatch? match, int now) {
    final prior = _bounds;
    final continuous =
        match != null &&
        _id == match.model.id &&
        _at != null &&
        now > _at! &&
        now - _at! <= 2000 &&
        prior != null &&
        (prior.x - match.bounds.x).abs() < .06 &&
        (prior.y - match.bounds.y).abs() < .06 &&
        (prior.width - match.bounds.width).abs() < .08 &&
        (prior.height - match.bounds.height).abs() < .08;
    _id = match?.model.id;
    _at = now;
    _bounds = match?.bounds;
    if (!continuous) {
      _guided = 0;
      return null;
    }
    // Periodic overview retains independent context and avoids permanent lock.
    if (++_guided >= 4) {
      _guided = 0;
      return null;
    }
    return match;
  }

  void reset() {
    _id = null;
    _at = null;
    _bounds = null;
    _guided = 0;
  }
}
