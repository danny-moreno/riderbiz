import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'visual_logo_catalog.dart';

class LogoLumaImage {
  const LogoLumaImage(this.bytes, this.width, this.height);
  final Uint8List bytes;
  final int width;
  final int height;
  void clear() => bytes.fillRange(0, bytes.length, 0);

  /// Only a bounded luminance thumbnail crosses the visual-worker boundary.
  static LogoLumaImage fromNv21(
    Uint8List bytes, {
    required int width,
    required int height,
    required int rowStride,
    required int rotation,
  }) {
    if (width <= 0 ||
        height <= 0 ||
        width.isOdd ||
        height.isOdd ||
        rowStride != width ||
        width * height > 16777216 ||
        bytes.length < width * height * 3 ~/ 2 ||
        !const [0, 90, 180, 270].contains(rotation)) {
      throw ArgumentError('Unsupported NV21 logo input.');
    }
    final ow = rotation == 90 || rotation == 270 ? height : width;
    final oh = rotation == 90 || rotation == 270 ? width : height;
    final scale = math.min(1.0, 480 / math.max(ow, oh));
    final tw = math.max(1, (ow * scale).round());
    final th = math.max(1, (oh * scale).round());
    final output = Uint8List(tw * th);
    for (var y = 0; y < th; y++) {
      for (var x = 0; x < tw; x++) {
        var total = 0;
        for (final dy in const [0.25, 0.75]) {
          for (final dx in const [0.25, 0.75]) {
            final ox = math.min(ow - 1, ((x + dx) * ow / tw).floor());
            final oy = math.min(oh - 1, ((y + dy) * oh / th).floor());
            final (sx, sy) = switch (rotation) {
              90 => (oy, height - 1 - ox),
              180 => (width - 1 - ox, height - 1 - oy),
              270 => (width - 1 - oy, ox),
              _ => (ox, oy),
            };
            total += bytes[sy * rowStride + sx];
          }
        }
        output[y * tw + x] = (total + 2) ~/ 4;
      }
    }
    return LogoLumaImage(output, tw, th);
  }
}

class VisualLogoTemplate {
  const VisualLogoTemplate({
    required this.id,
    required this.brandId,
    required this.aspect,
    required this.packedMask,
    required this.minimumScore,
    required this.source,
    required this.sourceKind,
    required this.featureHash,
  });
  final String id;
  final String brandId;
  final double aspect;
  final String packedMask;
  final double minimumScore;
  final String source;
  final String sourceKind;
  final String featureHash;
}

class VisualLogoHit {
  const VisualLogoHit({
    required this.brandId,
    required this.templateId,
    required this.score,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });
  final String brandId;
  final String templateId;

  /// Similarity, not a probability of a correct carrier assignment.
  final double score;
  final double x, y, width, height;
}

class VisualLogoScan {
  const VisualLogoScan({
    this.hits = const [],
    this.elapsedMilliseconds = 0,
    this.performed = true,
  });
  final List<VisualLogoHit> hits;
  final int elapsedMilliseconds;
  final bool performed;
}

abstract final class VisualLogoDetector {
  static Future<VisualLogoScan> detectOffThread(LogoLumaImage image) =>
      Isolate.run(() => _detectInWorker(image));

  static VisualLogoScan detect(
    LogoLumaImage image, {
    List<VisualLogoTemplate> templates = visualLogoCatalog,
  }) {
    final clock = Stopwatch()..start();
    final w = image.width, h = image.height;
    if (w <= 0 || h <= 0 || w > 480 || h > 480 || image.bytes.length != w * h) {
      throw ArgumentError('Invalid logo thumbnail.');
    }
    if (templates.length > 32) {
      throw ArgumentError('Visual catalog budget exceeded.');
    }
    final decoded = <(VisualLogoTemplate, Uint8List)>[];
    for (final template in templates) {
      if (template.packedMask.length != 256 ||
          !template.minimumScore.isFinite) {
        throw ArgumentError('Invalid logo template.');
      }
      final packed = base64Decode(template.packedMask);
      if (packed.length != 192 ||
          !template.aspect.isFinite ||
          template.aspect <= 0 ||
          template.minimumScore < 0.8 ||
          template.minimumScore > 1) {
        throw ArgumentError('Invalid logo template.');
      }
      final mask = Uint8List(1536);
      for (var i = 0; i < mask.length; i++) {
        mask[i] = (packed[i ~/ 8] >> (7 - i % 8)) & 1;
      }
      decoded.add((template, mask));
    }
    final histogram = Uint32List(256);
    for (final value in image.bytes) {
      histogram[value]++;
    }
    final threshold = _otsu(histogram, w * h).clamp(50, 200);
    final best = <String, VisualLogoHit>{};
    for (final limit in {threshold, math.max(50, (threshold * 0.78).floor())}) {
      final mask = Uint8List(w * h);
      for (var i = 0; i < mask.length; i++) {
        mask[i] = image.bytes[i] < limit ? 1 : 0;
      }
      final boxes = _candidateBoxes(mask, w, h);
      for (final box in boxes) {
        if (box.width < 20 || box.height < 8) {
          continue;
        }
        final canonical = _canonical(mask, w, box);
        if (canonical == null) {
          continue;
        }
        for (final (template, reference) in decoded) {
          final ratio = canonical.aspect / template.aspect;
          if (ratio < 0.65 || ratio > 1.5) {
            continue;
          }
          final score = _similarity(canonical.mask, reference);
          if (score < template.minimumScore) {
            continue;
          }
          final hit = VisualLogoHit(
            brandId: template.brandId,
            templateId: template.id,
            score: score,
            x: box.x / w,
            y: box.y / h,
            width: box.width / w,
            height: box.height / h,
          );
          if (score > (best[template.brandId]?.score ?? -1)) {
            best[template.brandId] = hit;
          }
        }
      }
      mask.fillRange(0, mask.length, 0);
    }
    // Different brands at the same location require a clear similarity margin.
    final hits = best.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    final accepted = <VisualLogoHit>[];
    for (final hit in hits) {
      var ambiguous = false;
      for (final other in hits) {
        if (hit.brandId == other.brandId) {
          continue;
        }
        final overlapX = math.max(
          0.0,
          math.min(hit.x + hit.width, other.x + other.width) -
              math.max(hit.x, other.x),
        );
        final overlapY = math.max(
          0.0,
          math.min(hit.y + hit.height, other.y + other.height) -
              math.max(hit.y, other.y),
        );
        final overlap =
            overlapX *
            overlapY /
            math.max(
              0.000001,
              math.min(hit.width * hit.height, other.width * other.height),
            );
        if (overlap > 0.5 && hit.score - other.score < 0.06) {
          ambiguous = true;
          break;
        }
      }
      if (!ambiguous) {
        accepted.add(hit);
      }
    }
    return VisualLogoScan(
      hits: List.unmodifiable(accepted),
      elapsedMilliseconds: clock.elapsedMilliseconds,
    );
  }

  static int _otsu(Uint32List hist, int total) {
    var sum = 0.0;
    for (var i = 0; i < 256; i++) {
      sum += i * hist[i];
    }
    var weight = 0, sumBack = 0.0, variance = -1.0, result = 0;
    for (var i = 0; i < 256; i++) {
      weight += hist[i];
      if (weight == 0) {
        continue;
      }
      final remaining = total - weight;
      if (remaining == 0) {
        break;
      }
      sumBack += i * hist[i];
      final difference = sumBack / weight - (sum - sumBack) / remaining;
      final v = weight * remaining * difference * difference;
      if (v > variance) {
        variance = v;
        result = i;
      }
    }
    return result;
  }

  static List<_Box> _components(
    Uint8List mask,
    int w,
    int h, {
    Uint8List? filtered,
  }) {
    final visited = Uint8List(mask.length);
    final queue = Int32List(mask.length);
    final boxes = <_Box>[];
    for (var start = 0; start < mask.length; start++) {
      if (mask[start] == 0 || visited[start] != 0) {
        continue;
      }
      var head = 0, tail = 1;
      queue[0] = start;
      visited[start] = 1;
      var left = start % w, right = left, top = start ~/ w, bottom = top;
      while (head < tail) {
        final pos = queue[head++];
        final x = pos % w, y = pos ~/ w;
        left = math.min(left, x);
        right = math.max(right, x);
        top = math.min(top, y);
        bottom = math.max(bottom, y);
        for (var dy = -1; dy <= 1; dy++) {
          final ny = y + dy;
          if (ny < 0 || ny >= h) {
            continue;
          }
          for (var dx = -1; dx <= 1; dx++) {
            final nx = x + dx;
            if (nx < 0 || nx >= w) {
              continue;
            }
            final next = ny * w + nx;
            if (visited[next] == 0 && mask[next] != 0) {
              visited[next] = 1;
              queue[tail++] = next;
            }
          }
        }
      }
      final box = _Box(left, top, right - left + 1, bottom - top + 1);
      boxes.add(box);
      if (filtered != null &&
          tail >= 2 &&
          box.width <= w * 0.96 &&
          box.height <= h * 0.6 &&
          tail < w * h * 0.25) {
        for (var i = 0; i < tail; i++) {
          filtered[queue[i]] = 1;
        }
      }
    }
    return boxes;
  }

  static Uint8List _dilate(Uint8List mask, int w, int h, int radiusX) {
    final result = Uint8List(mask.length);
    for (var i = 0; i < mask.length; i++) {
      if (mask[i] == 0) {
        continue;
      }
      final x = i % w, y = i ~/ w;
      for (var dy = -1; dy <= 1; dy++) {
        if (y + dy < 0 || y + dy >= h) {
          continue;
        }
        for (var dx = -radiusX; dx <= radiusX; dx++) {
          if (x + dx >= 0 && x + dx < w) {
            result[(y + dy) * w + x + dx] = 1;
          }
        }
      }
    }
    return result;
  }

  static List<_Box> _candidateBoxes(Uint8List mask, int w, int h) {
    final clean = Uint8List(mask.length);
    _components(mask, w, h, filtered: clean);
    final boxes = <String, _Box>{};
    for (final radius in [0, 1, 3]) {
      final grouped = radius == 0 ? clean : _dilate(clean, w, h, radius);
      for (final b in _components(grouped, w, h)) {
        final aspect = b.width / b.height;
        if (b.width < 18 ||
            b.height < 7 ||
            aspect < 1.1 ||
            aspect > 11 ||
            b.width > w * 0.96 ||
            b.height > h * 0.6) {
          continue;
        }
        var left = w, top = h, right = -1, bottom = -1;
        for (var y = b.y; y < b.y + b.height; y++) {
          for (var x = b.x; x < b.x + b.width; x++) {
            if (mask[y * w + x] != 0) {
              left = math.min(left, x);
              top = math.min(top, y);
              right = math.max(right, x);
              bottom = math.max(bottom, y);
            }
          }
        }
        if (right >= left) {
          final trimmed = _Box(left, top, right - left + 1, bottom - top + 1);
          boxes['$left,$top,$right,$bottom'] = trimmed;
        }
      }
      if (radius != 0) {
        grouped.fillRange(0, grouped.length, 0);
      }
    }
    clean.fillRange(0, clean.length, 0);
    final sorted = boxes.values.toList()
      ..sort((a, b) => (b.width * b.height).compareTo(a.width * a.height));
    return sorted.take(160).toList();
  }

  static _Canonical? _canonical(Uint8List image, int stride, _Box b) {
    final points = <(double, double)>[];
    var sx = 0.0, sy = 0.0;
    for (var y = 0; y < b.height; y++) {
      for (var x = 0; x < b.width; x++) {
        if (image[(b.y + y) * stride + b.x + x] != 0) {
          points.add((x.toDouble(), y.toDouble()));
          sx += x;
          sy += y;
        }
      }
    }
    if (points.length < 3) {
      return null;
    }
    final cx = sx / points.length, cy = sy / points.length;
    var xx = 0.0, yy = 0.0, xy = 0.0;
    for (final (x, y) in points) {
      xx += (x - cx) * (x - cx);
      yy += (y - cy) * (y - cy);
      xy += (x - cx) * (y - cy);
    }
    final angle = 0.5 * math.atan2(2 * xy, xx - yy);
    if (angle.abs() > math.pi / 5) {
      return null;
    }
    final ca = math.cos(angle), sa = math.sin(angle);
    var xMin = double.infinity, yMin = double.infinity;
    var xMax = double.negativeInfinity, yMax = double.negativeInfinity;
    final rotated = <(double, double)>[];
    for (final (x, y) in points) {
      final rx = (x - cx) * ca + (y - cy) * sa,
          ry = -(x - cx) * sa + (y - cy) * ca;
      rotated.add((rx, ry));
      xMin = math.min(xMin, rx);
      xMax = math.max(xMax, rx);
      yMin = math.min(yMin, ry);
      yMax = math.max(yMax, ry);
    }
    final w = xMax - xMin + 1, h = yMax - yMin + 1;
    final result = Uint8List(1536);
    for (final (x, y) in rotated) {
      final nx = ((x - xMin) / math.max(1, w - 1) * 63).round().clamp(0, 63);
      final ny = ((y - yMin) / math.max(1, h - 1) * 23).round().clamp(0, 23);
      result[ny * 64 + nx] = 1;
    }
    for (var y = 0; y < 24; y++) {
      for (var x = 0; x < 64; x++) {
        final ax = xMin + (x + 0.5) * w / 64, ay = yMin + (y + 0.5) * h / 24;
        final px = (ax * ca - ay * sa + cx).round(),
            py = (ax * sa + ay * ca + cy).round();
        if (px >= 0 &&
            px < b.width &&
            py >= 0 &&
            py < b.height &&
            image[(b.y + py) * stride + b.x + px] != 0) {
          result[y * 64 + x] = 1;
        }
      }
    }
    return _Canonical(result, w / h);
  }

  static double _similarity(Uint8List mask, Uint8List reference) {
    var a = 0, b = 0, both = 0, transitions = 0;
    for (var i = 0; i < mask.length; i++) {
      a += mask[i];
      b += reference[i];
      both += mask[i] * reference[i];
      if (i >= 64 && mask[i] != mask[i - 64]) {
        transitions++;
      }
    }
    if (a == 0 ||
        b == 0 ||
        a / b < 0.5 ||
        a / b > 1.45 ||
        a / mask.length > 0.8 ||
        transitions / (64 * 23) < 0.09) {
      return 0;
    }
    final pa = a / mask.length, pb = b / reference.length;
    final denominator = math.sqrt(pa * (1 - pa) * pb * (1 - pb));
    if (denominator <= 0 ||
        (both / mask.length - pa * pb) / denominator < 0.3) {
      return 0;
    }
    final md = _dilate(mask, 64, 24, 1), rd = _dilate(reference, 64, 24, 1);
    var supportedA = 0, supportedB = 0;
    for (var i = 0; i < mask.length; i++) {
      supportedA += mask[i] * rd[i];
      supportedB += reference[i] * md[i];
    }
    final precision = supportedA / a, recall = supportedB / b;
    final soft = 2 * precision * recall / math.max(0.001, precision + recall);
    return (0.65 * soft + 0.35 * (2 * both / (a + b))).clamp(0.0, 1.0);
  }
}

class _Box {
  const _Box(this.x, this.y, this.width, this.height);
  final int x, y, width, height;
}

class _Canonical {
  const _Canonical(this.mask, this.aspect);
  final Uint8List mask;
  final double aspect;
}

VisualLogoScan _detectInWorker(LogoLumaImage image) {
  try {
    return VisualLogoDetector.detect(image);
  } finally {
    image.clear();
  }
}
