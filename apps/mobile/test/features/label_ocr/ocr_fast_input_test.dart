import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_fast_input.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_image_quality.dart';

Uint8List image(int width, int height) {
  final bytes = Uint8List(width * height * 3 ~/ 2);
  for (var i = 0; i < width * height; i++) {
    bytes[i] = (i * 13 + i ~/ width * 7) % 256;
  }
  for (var i = width * height; i < bytes.length; i += 2) {
    bytes[i] = 19;
    bytes[i + 1] = 201;
  }
  return bytes;
}

OcrPreparedInput prepare(
  Uint8List bytes,
  int width,
  int height, {
  bool detail = false,
  bool enhance = false,
}) => OcrFastInput.prepare(
  bytes,
  width: width,
  height: height,
  rowStride: width,
  detail: detail,
  enhance: enhance,
);

void main() {
  test('two fresh fast attempts always followed by a detail attempt', () {
    final schedule = OcrInputSchedule();
    expect(List.generate(9, (_) => schedule.takeDetail(enabled: true)), [
      false,
      false,
      true,
      false,
      false,
      true,
      false,
      false,
      true,
    ]);
    schedule.reset();
    expect(schedule.takeDetail(enabled: true), isFalse);
    expect(schedule.takeDetail(enabled: false), isTrue);
  });

  test('detail attempts include both raw and enhanced captures', () {
    final sizes = OcrInputSchedule();
    final variants = OcrVariantSchedule();
    final detailVariants = <OcrFrameVariant>[];
    for (var i = 0; i < 6; i++) {
      final detail = sizes.takeDetail(enabled: true);
      final variant = variants.takeNext(enabled: true);
      if (detail) {
        detailVariants.add(variant);
      }
    }
    expect(detailVariants, [
      OcrFrameVariant.original,
      OcrFrameVariant.localContrast,
    ]);
  });

  test('1920x1080 becomes packed 1280x720 without changing source', () {
    final bytes = image(1920, 1080);
    final before = Uint8List.fromList(bytes);
    final result = prepare(bytes, 1920, 1080);
    expect(result.width, 1280);
    expect(result.height, 720);
    expect(result.bytes.length, 1280 * 720 * 3 ~/ 2);
    expect(bytes, before);
    expect(
      result.bytes.sublist(1280 * 720).whereIndexedParity(0),
      everyElement(19),
    );
    expect(
      result.bytes.sublist(1280 * 720).whereIndexedParity(1),
      everyElement(201),
    );
  });

  test('portrait and 4:3 inputs preserve full frame and even geometry', () {
    for (final dimensions in [
      [1080, 1920],
      [1920, 1440],
    ]) {
      final result = prepare(
        image(dimensions[0], dimensions[1]),
        dimensions[0],
        dimensions[1],
      );
      expect(math.max(result.width, result.height), 1280);
      expect(result.width.isEven && result.height.isEven, isTrue);
      expect(
        (result.width / result.height - dimensions[0] / dimensions[1]).abs(),
        lessThan(0.003),
      );
    }
  });

  test('detail path preserves every input byte, including chroma', () {
    final bytes = image(1920, 1080);
    final result = prepare(bytes, 1920, 1080, detail: true);
    expect(result.width, 1920);
    expect(result.height, 1080);
    expect(result.bytes, bytes);
    expect(identical(result.bytes, bytes), isFalse);
  });

  test('already small images are never enlarged', () {
    for (final size in [
      [64, 64],
      [1280, 720],
      [720, 1280],
    ]) {
      final bytes = image(size[0], size[1]);
      final result = prepare(bytes, size[0], size[1]);
      expect(result.width, size[0]);
      expect(result.height, size[1]);
      expect(result.bytes, bytes);
    }
  });

  test('bilinear averaging treats V and U as separate channels', () {
    const w = 2560, h = 4;
    final bytes = Uint8List(w * h * 3 ~/ 2);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        bytes[y * w + x] = x.isEven ? 0 : 100;
      }
    }
    for (var i = w * h; i < bytes.length; i += 2) {
      final even = ((i - w * h) ~/ 2).isEven;
      bytes[i] = even ? 10 : 30;
      bytes[i + 1] = even ? 100 : 200;
    }
    final result = prepare(bytes, w, h);
    expect(result.width, 1280);
    expect(result.height, 2);
    expect(result.bytes.take(2560), everyElement(50));
    final chroma = result.bytes.sublist(2560);
    expect(chroma.whereIndexedParity(0), everyElement(20));
    expect(chroma.whereIndexedParity(1), everyElement(150));
  });

  test('resizing keeps distinct marks at all four corners', () {
    final bytes = image(1920, 1080)..fillRange(0, 1920 * 1080, 220);
    for (final corner in [
      [0, 0, 10],
      [1880, 0, 40],
      [0, 1040, 70],
      [1880, 1040, 100],
    ]) {
      for (var y = corner[1]; y < corner[1] + 40; y++) {
        bytes.fillRange(
          y * 1920 + corner[0],
          y * 1920 + corner[0] + 40,
          corner[2],
        );
      }
    }
    final result = prepare(bytes, 1920, 1080);
    expect(result.bytes[0], 10);
    expect(result.bytes[1279], 40);
    expect(result.bytes[719 * 1280], 70);
    expect(result.bytes[720 * 1280 - 1], 100);
  });

  test('enhancement after resizing equals separate operations', () {
    final bytes = image(1920, 1080);
    final small = prepare(bytes, 1920, 1080);
    final expected = OcrLumaProcessor.enhance(
      small.bytes,
      width: 1280,
      height: 720,
      rowStride: 1280,
    );
    expect(prepare(bytes, 1920, 1080, enhance: true).bytes, expected);
  });

  test('detail enhancement retains existing quality algorithm', () {
    final bytes = image(64, 64);
    expect(
      prepare(bytes, 64, 64, detail: true, enhance: true).bytes,
      OcrLumaProcessor.enhance(bytes, width: 64, height: 64, rowStride: 64),
    );
  });

  test('invalid geometry fails before mutating the caller buffer', () {
    final bytes = image(64, 64);
    final before = Uint8List.fromList(bytes);
    for (final geometry in [
      [63, 64, 63],
      [64, 63, 64],
      [64, 64, 80],
      [0, 64, 0],
      [4096, 8192, 4096],
    ]) {
      expect(
        () => OcrFastInput.prepare(
          bytes,
          width: geometry[0],
          height: geometry[1],
          rowStride: geometry[2],
          detail: false,
          enhance: false,
        ),
        throwsArgumentError,
      );
    }
    expect(() => prepare(Uint8List(10), 64, 64), throwsArgumentError);
    expect(bytes, before);
  });

  test(
    'worker output matches synchronous input and leaves caller untouched',
    () async {
      final bytes = image(1920, 1080);
      final before = Uint8List.fromList(bytes);
      final expected = prepare(bytes, 1920, 1080, enhance: true);
      final actual = await OcrFastInput.prepareOffThread(
        bytes,
        width: 1920,
        height: 1080,
        rowStride: 1920,
        detail: false,
        enhance: true,
      );
      expect(actual.width, expected.width);
      expect(actual.height, expected.height);
      expect(actual.bytes, expected.bytes);
      expect(bytes, before);
    },
  );
}

extension on List<int> {
  Iterable<int> whereIndexedParity(int parity) sync* {
    for (var i = parity; i < length; i += 2) {
      yield this[i];
    }
  }
}
