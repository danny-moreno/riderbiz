import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_image_quality.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_light_policy.dart';

Uint8List nv21(int w, int h, int y) {
  final bytes = Uint8List(w * h * 3 ~/ 2 + 4)..fillRange(0, w * h, y);
  for (var i = w * h; i < bytes.length; i++) {
    bytes[i] = i % 256;
  }
  return bytes;
}

void main() {
  test('one variant per fresh frame, originals first and after reset', () {
    final schedule = OcrVariantSchedule();
    expect(schedule.takeNext(enabled: true), OcrFrameVariant.original);
    expect(schedule.takeNext(enabled: true), OcrFrameVariant.localContrast);
    expect(schedule.takeNext(enabled: true), OcrFrameVariant.original);
    schedule.reset();
    expect(schedule.takeNext(enabled: true), OcrFrameVariant.original);
    for (var i = 0; i < 5; i++) {
      expect(schedule.takeNext(enabled: false), OcrFrameVariant.original);
    }
  });

  test('source, NV21 chroma and trailing bytes stay unchanged', () {
    final input = nv21(64, 64, 120);
    final before = Uint8List.fromList(input);
    final result = OcrLumaProcessor.enhance(
      input,
      width: 64,
      height: 64,
      rowStride: 64,
    );
    expect(input, before);
    expect(identical(input, result), isFalse);
    expect(result.sublist(4096), before.sublist(4096));
  });

  test('local correction reduces paper shadow and keeps ink in place', () {
    const w = 128;
    const h = 64;
    final input = nv21(w, h, 220);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < 64; x++) {
        input[y * w + x] = 110;
      }
    }
    // A thin printed mark in each region; neither is moved or invented.
    for (var y = 20; y < 40; y++) {
      input[y * w + 16] = 80;
      input[y * w + 112] = 190;
    }
    final result = OcrLumaProcessor.enhance(
      input,
      width: w,
      height: h,
      rowStride: w,
    );
    final shadowDelta = (result[10 * w + 16] - result[10 * w + 112]).abs();
    expect(shadowDelta, lessThan(110));
    expect(result[30 * w + 16], lessThan(result[30 * w + 15]));
    expect(result[30 * w + 112], lessThan(result[30 * w + 111]));
    expect(result[30 * w + 15] - result[30 * w + 16], greaterThan(30));
  });

  test('almost black scene remains unchanged', () {
    final input = nv21(64, 64, 20);
    expect(
      OcrLumaProcessor.enhance(input, width: 64, height: 64, rowStride: 64),
      input,
    );
  });

  test('illumination probe samples the center and reports p70', () {
    final input = nv21(64, 64, 10);
    for (var y = 12; y < 52; y++) {
      for (var x = 12; x < 52; x++) {
        input[y * 64 + x] = 150;
      }
    }
    final result = OcrLumaProcessor.sample(
      input,
      width: 64,
      height: 64,
      rowStride: 64,
    );
    expect(result.percentile70, 150);
    expect(result.samples, greaterThan(0));
  });

  test(
    'invalid NV21 dimensions, stride or length are rejected without mutation',
    () {
      for (final geometry in [
        [63, 64, 63],
        [64, 63, 64],
        [64, 64, 80],
        [0, 64, 0],
        [4096, 8192, 4096],
      ]) {
        final bytes = nv21(64, 64, 120);
        final before = Uint8List.fromList(bytes);
        expect(
          () => OcrLumaProcessor.enhance(
            bytes,
            width: geometry[0],
            height: geometry[1],
            rowStride: geometry[2],
          ),
          throwsArgumentError,
        );
        expect(bytes, before);
      }
      expect(
        () => OcrLumaProcessor.enhance(
          Uint8List(10),
          width: 64,
          height: 64,
          rowStride: 64,
        ),
        throwsArgumentError,
      );
    },
  );

  test(
    'isolate result equals synchronous processing and preserves caller bytes',
    () async {
      final bytes = nv21(64, 64, 120);
      final before = Uint8List.fromList(bytes);
      final expected = OcrLumaProcessor.enhance(
        bytes,
        width: 64,
        height: 64,
        rowStride: 64,
      );
      final actual = await OcrLumaProcessor.enhanceOffThread(
        bytes,
        width: 64,
        height: 64,
        rowStride: 64,
      );
      expect(actual, expected);
      expect(bytes, before);
    },
  );

  test('automatic light needs persistent darkness and stays latched', () {
    final policy = OcrLightPolicy();
    expect(policy.observe(luma70: 50, nowMilliseconds: 0), isFalse);
    expect(policy.observe(luma70: 50, nowMilliseconds: 300), isFalse);
    expect(policy.observe(luma70: 50, nowMilliseconds: 400), isTrue);
    expect(policy.observe(luma70: 220, nowMilliseconds: 1000), isTrue);
    policy.reset();
    expect(policy.observe(luma70: 220, nowMilliseconds: 1100), isFalse);
  });

  test('bright interruption and backwards clock reset dark history', () {
    final policy = OcrLightPolicy();
    expect(policy.observe(luma70: 20, nowMilliseconds: 0), isFalse);
    expect(policy.observe(luma70: 80, nowMilliseconds: 400), isFalse);
    expect(policy.observe(luma70: 20, nowMilliseconds: 500), isFalse);
    expect(policy.observe(luma70: 20, nowMilliseconds: 899), isFalse);
    expect(policy.observe(luma70: 20, nowMilliseconds: 900), isTrue);
    expect(policy.observe(luma70: 20, nowMilliseconds: 100), isFalse);
  });

  test('torch on at the dimmer 10 % (4-5 lux), off at 30 % (9-12 lux) (27/11/2026)', () {
    final p = OcrLightPolicy();
    expect(p.observe(luma70: 150, nowMilliseconds: 0, lux: 0), isFalse); // settling
    expect(p.observe(luma70: 150, nowMilliseconds: 2000, lux: 12), isFalse);
    expect(p.observe(luma70: 150, nowMilliseconds: 3000, lux: 5), isFalse);
    expect(p.observe(luma70: 150, nowMilliseconds: 3400, lux: 5), isTrue);
    expect(p.observe(luma70: 150, nowMilliseconds: 4000, lux: 7), isTrue); // no flicker
    expect(p.observe(luma70: 150, nowMilliseconds: 4500, lux: 10), isTrue);
    expect(p.observe(luma70: 150, nowMilliseconds: 5600, lux: 10), isFalse);
    final table = OcrLightPolicy();
    for (var t = 0; t < 5000; t += 500) {
      expect(table.observe(luma70: 30, nowMilliseconds: t, lux: 42), isFalse);
    }
  });
}
