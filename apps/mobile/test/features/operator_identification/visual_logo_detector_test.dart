import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/operator_identification/visual_logo_catalog.dart';
import 'package:riderbiz_mobile/features/operator_identification/visual_logo_detector.dart';

LogoLumaImage scene(
  VisualLogoTemplate template, {
  int logoWidth = 160,
  double angle = 0,
  bool shadow = false,
}) {
  const w = 400, h = 240;
  final data = Uint8List(w * h)..fillRange(0, w * h, 225);
  final packed = base64Decode(template.packedMask);
  final logoHeight = (logoWidth / template.aspect).round();
  final ca = math.cos(angle), sa = math.sin(angle);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (shadow) {
        data[y * w + x] = 170 + (x * 55 ~/ w);
      }
      final dx = (x - w / 2) * ca + (y - h / 2) * sa;
      final dy = -(x - w / 2) * sa + (y - h / 2) * ca;
      final nx = ((dx / logoWidth + .5) * 64).floor();
      final ny = ((dy / logoHeight + .5) * 24).floor();
      if (nx >= 0 && nx < 64 && ny >= 0 && ny < 24) {
        final bit = ny * 64 + nx;
        if ((packed[bit ~/ 8] >> (7 - bit % 8)) & 1 != 0) {
          data[y * w + x] = 30;
        }
      }
    }
  }
  return LogoLumaImage(data, w, h);
}

void main() {
  for (final id in [
    'amazon_smile',
    'dhl',
    'dhl_core',
    'ctt_express_horizontal',
    'ctt_express_observed',
  ]) {
    test('visual route without text: $id', () {
      final template = visualLogoCatalog.singleWhere((t) => t.id == id);
      final scan = VisualLogoDetector.detect(scene(template));
      expect(scan.hits.map((h) => h.brandId), contains(template.brandId));
      expect(scan.hits.every((h) => h.score <= 1 && h.score >= 0), isTrue);
    });
  }
  test('Amazon shape supports different scales, slight tilt and shadow', () {
    final t = visualLogoCatalog.first;
    for (final width in [100, 160, 220]) {
      for (final tilt in [-.10, 0.0, .10]) {
        final scan = VisualLogoDetector.detect(
          scene(t, logoWidth: width, angle: tilt, shadow: true),
        );
        expect(
          scan.hits.map((h) => h.brandId),
          contains('amazon'),
          reason: 'width=$width tilt=$tilt',
        );
      }
    }
  });
  test(
    'blank, dark, straight lines, rectangles and barcodes remain unknown',
    () {
      const w = 400, h = 240;
      for (final type in [
        'white',
        'black',
        'bar',
        'barcode',
        'square',
        'checker',
        'noise',
      ]) {
        final data = Uint8List(w * h)
          ..fillRange(0, w * h, type == 'black' ? 0 : 230);
        final random = math.Random(741);
        for (var y = 70; y < 150; y++) {
          for (var x = 60; x < 340; x++) {
            final ink = switch (type) {
              'bar' => y >= 100 && y < 115,
              'barcode' => x % 7 < 3,
              'square' => x == 60 || x == 339 || y == 70 || y == 149,
              'checker' => (x ~/ 4 + y ~/ 4).isEven,
              'noise' => random.nextBool(),
              _ => false,
            };
            if (ink) {
              data[y * w + x] = 25;
            }
          }
        }
        expect(
          VisualLogoDetector.detect(LogoLumaImage(data, w, h)).hits,
          isEmpty,
          reason: type,
        );
      }
    },
  );
  test('NV21 thumbnail rotates correctly and preserves caller bytes', () {
    final bytes = Uint8List(8 * 4 * 3 ~/ 2);
    for (var i = 0; i < 32; i++) {
      bytes[i] = i;
    }
    final before = Uint8List.fromList(bytes);
    for (final rotation in [0, 90, 180, 270]) {
      final image = LogoLumaImage.fromNv21(
        bytes,
        width: 8,
        height: 4,
        rowStride: 8,
        rotation: rotation,
      );
      expect(image.width, rotation == 90 || rotation == 270 ? 4 : 8);
      expect(image.height, rotation == 90 || rotation == 270 ? 8 : 4);
      expect(image.bytes.first, {0: 0, 90: 24, 180: 31, 270: 7}[rotation]);
    }
    expect(bytes, before);
  });
  test('invalid geometry, rotation and oversized thumbnails are rejected', () {
    expect(
      () => LogoLumaImage.fromNv21(
        Uint8List(10),
        width: 8,
        height: 4,
        rowStride: 8,
        rotation: 90,
      ),
      throwsArgumentError,
    );
    expect(
      () => LogoLumaImage.fromNv21(
        Uint8List(48),
        width: 8,
        height: 4,
        rowStride: 8,
        rotation: 45,
      ),
      throwsArgumentError,
    );
    expect(
      () => VisualLogoDetector.detect(LogoLumaImage(Uint8List(481), 481, 1)),
      throwsArgumentError,
    );
  });
  test(
    'worker agrees with direct detection and does not clear caller input',
    () async {
      final image = scene(visualLogoCatalog.first);
      final before = Uint8List.fromList(image.bytes);
      final expected = VisualLogoDetector.detect(image);
      final actual = await VisualLogoDetector.detectOffThread(image);
      expect(
        actual.hits.map((h) => h.brandId),
        expected.hits.map((h) => h.brandId),
      );
      expect(image.bytes, before);
    },
  );
  test('catalog keeps explicit experimental provenance and compact shapes', () {
    expect(
      visualLogoCatalog.map((t) => t.id).toSet().length,
      visualLogoCatalog.length,
    );
    expect(
      visualLogoCatalog.every((t) => base64Decode(t.packedMask).length == 192),
      isTrue,
    );
    expect(visualLogoCatalog.map((t) => t.brandId).toSet(), {
      'amazon',
      'dhl',
      'ctt_express',
    });
  });
}
