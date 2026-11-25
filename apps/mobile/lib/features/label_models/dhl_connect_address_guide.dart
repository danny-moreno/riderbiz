import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import '../operator_identification/visual_logo_detector.dart';
import '../operator_identification/operator_evidence.dart';
import 'label_model.dart';

/// Built-in recipient-block geometry. Never reads or stores example addresses.
abstract final class DhlConnectAddressGuide {
  static const name = 'DHL Parcel Connect · destinatario esquinado';
  static bool eligibleText(String text, VisualLogoScan scan) {
    final evidence = OperatorEvidenceResolver.resolve(
      text: text,
      visualBrands: scan.performed ? scan.hits.map((h) => h.brandId) : const [],
    );
    return evidence.isKnown &&
        evidence.brand?.id == 'dhl' &&
        OperatorEvidenceResolver.textBrands(text).contains('dhl');
  }

  static bool eligible(VisualLogoScan scan) =>
      scan.performed &&
      scan.hits.any((h) => h.brandId == 'dhl') &&
      !scan.hits.any((h) => h.brandId != 'dhl' && h.brandId != 'amazon');
  static Future<LabelRegion?> locateOffThread(
    LogoLumaImage image, {
    required bool dhlVisible,
  }) => Isolate.run(() {
    try {
      return locate(image, dhlVisible: dhlVisible);
    } finally {
      image.clear();
    }
  });
  static LabelRegion? locate(LogoLumaImage image, {required bool dhlVisible}) {
    final w = image.width, h = image.height, b = image.bytes;
    if (!dhlVisible ||
        w < 32 ||
        h < 32 ||
        w > 480 ||
        h > 480 ||
        b.length != w * h) {
      return null;
    }
    final histogram = List<int>.filled(256, 0);
    for (final value in b) {
      histogram[value]++;
    }
    int quantile(double q) {
      var count = 0;
      for (var i = 0; i < 256; i++) {
        count += histogram[i];
        if (count >= b.length * q) return i;
      }
      return 255;
    }

    final low = quantile(.02), high = quantile(.90);
    if (high - low < 35) return null;
    LabelRegion? selected;
    // Dark surroundings can occupy the low percentile while grey printed ink
    // is substantially brighter. Evaluate both segmentations; require their
    // detected rectangles to agree rather than selecting between two boxes.
    for (final fraction in const [.35, .55]) {
      final regions = _regions(image, low + (high - low) * fraction);
      if (regions.length > 1) return null;
      if (regions.isEmpty) continue;
      final current = regions.single;
      if (selected != null && !_sameBox(selected, current)) return null;
      selected = current;
    }
    return selected;
  }

  static bool _sameBox(LabelRegion a, LabelRegion b) =>
      (a.x - b.x).abs() <= .025 &&
      (a.y - b.y).abs() <= .025 &&
      (a.right - b.right).abs() <= .025 &&
      (a.bottom - b.bottom).abs() <= .025;

  static List<LabelRegion> _regions(LogoLumaImage image, double threshold) {
    final w = image.width, h = image.height, b = image.bytes;
    final seen = Uint8List(b.length), queue = Uint32List(b.length);
    final corners = <(int, int, int, int, int, int)>[];
    for (var i = 0; i < b.length; i++) {
      if (seen[i] != 0 || b[i] >= threshold) continue;
      var head = 0, tail = 1, x0 = w, y0 = h, x1 = 0, y1 = 0;
      queue[0] = i;
      seen[i] = 1;
      while (head < tail) {
        final p = queue[head++], x = p % w, y = p ~/ w;
        x0 = math.min(x0, x);
        y0 = math.min(y0, y);
        x1 = math.max(x1, x);
        y1 = math.max(y1, y);
        void add(int n) {
          if (seen[n] == 0 && b[n] < threshold) {
            seen[n] = 1;
            queue[tail++] = n;
          }
        }

        if (x > 0) add(p - 1);
        if (x + 1 < w) add(p + 1);
        if (y > 0) add(p - w);
        if (y + 1 < h) add(p + w);
      }
      final cw = x1 - x0 + 1, ch = y1 - y0 + 1, area = cw * ch;
      if (cw < 5 ||
          ch < 5 ||
          cw > w * .22 ||
          ch > h * .20 ||
          cw / ch < .55 ||
          cw / ch > 1.8 ||
          tail < area * .1 ||
          tail > area * .65 ||
          x0 == 0 ||
          y0 == 0 ||
          x1 == w - 1 ||
          y1 == h - 1) {
        continue;
      }
      final band = math.max(1, (math.min(cw, ch) * .14).round());
      double density(int a, int c, int width, int height) {
        var ink = 0;
        for (var y = c; y < c + height; y++) {
          for (var x = a; x < a + width; x++) {
            if (b[y * w + x] < threshold) ink++;
          }
        }
        return ink / (width * height);
      }

      final left = density(x0, y0, band, ch),
          right = density(x1 - band + 1, y0, band, ch),
          top = density(x0, y0, cw, band),
          bottom = density(x0, y1 - band + 1, cw, band);
      if (density(x0 + band, y0 + band, cw - 2 * band, ch - 2 * band) > .18) {
        continue;
      }
      final orientations = [
        (left, top, right, bottom),
        (right, top, left, bottom),
        (left, bottom, right, top),
        (right, bottom, left, top),
      ];
      final possible = <int>[];
      for (var o = 0; o < 4; o++) {
        final s = orientations[o];
        if (s.$1 >= .35 &&
            s.$2 >= .35 &&
            s.$1 + s.$2 >= .82 &&
            s.$3 <= .42 &&
            s.$4 <= .42) {
          possible.add(o);
        }
      }
      if (possible.length == 1) {
        corners.add((possible.single, x0, y0, x1, y1, band));
      }
      if (corners.length > 64) return const [];
    }
    final hits = <LabelRegion>[];
    for (final tl in corners.where((c) => c.$1 == 0)) {
      for (final tr in corners.where((c) => c.$1 == 1)) {
        final width = tr.$2 - tl.$2;
        if (width < w * .25 || (tl.$3 - tr.$3).abs() > h * .05) continue;
        for (final bl in corners.where((c) => c.$1 == 2)) {
          final height = bl.$3 - tl.$3;
          if (height < h * .04 ||
              width / height < 1.8 ||
              width / height > 6.5 ||
              (tl.$2 - bl.$2).abs() > width * .1) {
            continue;
          }
          for (final br in corners.where((c) => c.$1 == 3)) {
            if ((tr.$2 - br.$2).abs() > width * .1 ||
                (bl.$5 - br.$5).abs() > height * .18 ||
                (height - (br.$3 - tr.$3)).abs() > height * .25) {
              continue;
            }
            final sizes = [
              tl,
              tr,
              bl,
              br,
            ].map((c) => math.min(c.$4 - c.$2 + 1, c.$5 - c.$3 + 1)).toList();
            if (sizes.reduce(math.min) < sizes.reduce(math.max) * .55) continue;
            final left = math.max(tl.$2 + tl.$6, bl.$2 + bl.$6) + 1,
                right = math.min(tr.$4 - tr.$6, br.$4 - br.$6) - 1;
            final top = math.max(tl.$3 + tl.$6, tr.$3 + tr.$6) + 1,
                bottom = math.min(bl.$5 - bl.$6, br.$5 - br.$6) - 1;
            if (top > h * .45 ||
                bottom > h * .7 ||
                right - left < w * .25 ||
                bottom - top < h * .035) {
              continue;
            }
            final r = LabelRegion(
              left / w,
              top / h,
              (right - left) / w,
              (bottom - top) / h,
            );
            if (r.valid) hits.add(r);
            if (hits.length > 1) return hits;
          }
        }
      }
    }
    return hits;
  }
}

class DhlConnectGuideTracker {
  LabelRegion? _region;
  int? _at;
  int _guided = 0;
  void reset() {
    _region = null;
    _at = null;
    _guided = 0;
  }

  LabelRegion? take(
    LabelRegion? region,
    int now, {
    bool periodicGeneral = true,
  }) {
    final before = _region, at = _at;
    final stable =
        region != null &&
        before != null &&
        at != null &&
        now > at &&
        now - at <= 2000 &&
        (region.x - before.x).abs() < .025 &&
        (region.y - before.y).abs() < .025 &&
        (region.width - before.width).abs() < .04 &&
        (region.height - before.height).abs() < .03;
    _region = region;
    _at = now;
    if (!stable) {
      _guided = 0;
      return null;
    }
    if (periodicGeneral && ++_guided > 3) {
      _guided = 0;
      return null;
    }
    return region;
  }
}
