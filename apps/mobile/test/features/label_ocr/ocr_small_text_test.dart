import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_small_text_input.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_small_text_policy.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';

final partial = RealLabelProbeParser.parse('Calle Roble 4\n31001');
final complete = RealLabelProbeParser.parse(
  'Calle Roble 4\n31001 Villa Ejemplo',
);

void main() {
  test(
    'two overviews precede detail when small address fields are missing',
    () {
      final p = OcrSmallTextPolicy();
      expect(
        p.take(previousDraft: null, nowMilliseconds: 0),
        OcrSmallTextView.overview,
      );
      expect(
        p.take(previousDraft: partial, nowMilliseconds: 300),
        OcrSmallTextView.overview,
      );
      expect(
        p.take(previousDraft: partial, nowMilliseconds: 600),
        OcrSmallTextView.upper,
      );
    },
  );
  test('complete overview requires no detailed recovery', () {
    final p = OcrSmallTextPolicy();
    for (var i = 0; i < 10; i++) {
      expect(
        p.take(previousDraft: complete, nowMilliseconds: i * 300),
        OcrSmallTextView.overview,
      );
    }
  });
  test('successful detailed view stays available for fresh confirmations', () {
    final p = OcrSmallTextPolicy();
    p.take(previousDraft: partial, nowMilliseconds: 0);
    p.take(previousDraft: partial, nowMilliseconds: 300);
    p.take(previousDraft: partial, nowMilliseconds: 600);
    expect(
      p.take(previousDraft: complete, nowMilliseconds: 900),
      OcrSmallTextView.upper,
    );
    expect(
      p.take(previousDraft: complete, nowMilliseconds: 1200),
      OcrSmallTextView.upper,
    );
  });
  test(
    'unsuccessful recovery is throttled and explores overlapping regions',
    () {
      final p = OcrSmallTextPolicy();
      final modes = <OcrSmallTextView>[];
      for (var t = 0; t <= 4200; t += 300) {
        modes.add(p.take(previousDraft: partial, nowMilliseconds: t));
      }
      final detail = modes
          .where((m) => m != OcrSmallTextView.overview)
          .toList();
      expect(detail, [
        OcrSmallTextView.upper,
        OcrSmallTextView.lower,
        OcrSmallTextView.nativeFull,
        OcrSmallTextView.upper,
      ]);
    },
  );
  for (final ambiguous in [false, true]) {
    test(
      'full context is retained for ${ambiguous ? 'conflicts' : 'missing streets'}',
      () {
        final p = OcrSmallTextPolicy();
        final d = RealLabelProbeParser.parse(
          ambiguous
              ? 'Calle Roble 4\n31001 Villa Uno\nCalle Sauce 9\n28001 Villa Dos'
              : '',
        );
        p.take(previousDraft: d, nowMilliseconds: 0);
        p.take(previousDraft: d, nowMilliseconds: 300);
        expect(
          p.take(previousDraft: d, nowMilliseconds: 600),
          OcrSmallTextView.nativeFull,
        );
      },
    );
  }
  test('reset and backwards clock restart with complete-frame overview', () {
    final p = OcrSmallTextPolicy();
    for (final t in [0, 300, 600]) {
      p.take(previousDraft: partial, nowMilliseconds: t);
    }
    expect(
      p.take(previousDraft: complete, nowMilliseconds: 10),
      OcrSmallTextView.overview,
    );
    p.reset();
    expect(
      p.take(previousDraft: partial, nowMilliseconds: 1000),
      OcrSmallTextView.overview,
    );
  });
  test('missing postal code also activates recovery', () {
    final p = OcrSmallTextPolicy();
    final d = RealLabelProbeParser.parse('Calle Roble 4\nVilla Ejemplo');
    for (final t in [0, 300]) {
      p.take(previousDraft: d, nowMilliseconds: t);
    }
    expect(
      p.take(previousDraft: d, nowMilliseconds: 600),
      OcrSmallTextView.upper,
    );
  });
  for (final rotation in [0, 90, 180, 270]) {
    for (final view in [OcrSmallTextView.upper, OcrSmallTextView.lower]) {
      test('NV21 crop preserves luma and VU pairs: $rotation $view', () {
        const w = 20, h = 30;
        final data = Uint8List.fromList(
          List.generate(w * h * 3 ~/ 2, (i) => i % 251),
        );
        final original = Uint8List.fromList(data);
        final input = OcrSmallTextInput.prepare(
          data,
          width: w,
          height: h,
          rowStride: w,
          rotation: rotation,
          view: view,
          enhance: false,
        );
        final horizontal = rotation == 90 || rotation == 270;
        final axis = horizontal ? w : h;
        final reverse = rotation == 180 || rotation == 270;
        final lower = view == OcrSmallTextView.lower;
        final startFraction = reverse
            ? (lower ? 0.0 : .28)
            : (lower ? 0.28 : 0.0);
        final endFraction = reverse
            ? (lower ? 0.72 : 1.0)
            : (lower ? 1.0 : .72);
        // Independent outward rounding, accounting for floating-point epsilon.
        final start = (axis * startFraction).floor() ~/ 2 * 2;
        final end = ((axis * endFraction).ceil() + 1) ~/ 2 * 2;
        final x0 = horizontal ? start : 0, y0 = horizontal ? 0 : start;
        expect(input.width, horizontal ? end - start : w);
        expect(input.height, horizontal ? h : end - start);
        expect(input.rotation, rotation);
        for (var y = 0; y < input.height; y++) {
          for (var x = 0; x < input.width; x++) {
            expect(
              input.bytes[y * input.width + x],
              data[(y0 + y) * w + x0 + x],
            );
          }
        }
        for (var y = 0; y < input.height ~/ 2; y++) {
          for (var x = 0; x < input.width; x++) {
            expect(
              input.bytes[input.width * input.height + y * input.width + x],
              data[w * h + (y0 ~/ 2 + y) * w + x0 + x],
            );
          }
        }
        expect(data, original);
      });
    }
  }
  test(
    'overview is bounded, native detail retains pixels and neither upscales',
    () {
      final data = Uint8List(1920 * 1080 * 3 ~/ 2)
        ..fillRange(0, 1920 * 1080, 180);
      final overview = OcrSmallTextInput.prepare(
        data,
        width: 1920,
        height: 1080,
        rowStride: 1920,
        rotation: 90,
        view: OcrSmallTextView.overview,
        enhance: false,
      );
      expect((overview.width, overview.height), (1280, 720));
      final detail = OcrSmallTextInput.prepare(
        data,
        width: 1920,
        height: 1080,
        rowStride: 1920,
        rotation: 90,
        view: OcrSmallTextView.nativeFull,
        enhance: false,
      );
      expect((detail.width, detail.height), (1920, 1080));
      expect(detail.bytes, data);
      final tiny = OcrSmallTextInput.prepare(
        Uint8List(300),
        width: 20,
        height: 10,
        rowStride: 20,
        rotation: 0,
        view: OcrSmallTextView.overview,
        enhance: false,
      );
      expect((tiny.width, tiny.height), (20, 10));
    },
  );
  test('enhancement preserves chroma and does not mutate source', () {
    final data = Uint8List.fromList(
      List.generate(20 * 30 * 3 ~/ 2, (i) => i % 251),
    );
    final plain = OcrSmallTextInput.prepare(
      data,
      width: 20,
      height: 30,
      rowStride: 20,
      rotation: 90,
      view: OcrSmallTextView.upper,
      enhance: false,
    );
    final enhanced = OcrSmallTextInput.prepare(
      data,
      width: 20,
      height: 30,
      rowStride: 20,
      rotation: 90,
      view: OcrSmallTextView.upper,
      enhance: true,
    );
    expect(
      enhanced.bytes.skip(enhanced.width * enhanced.height),
      plain.bytes.skip(plain.width * plain.height),
    );
    expect(
      data,
      Uint8List.fromList(List.generate(20 * 30 * 3 ~/ 2, (i) => i % 251)),
    );
  });
  test(
    'worker output matches local preparation while preserving caller input',
    () async {
      final data = Uint8List.fromList(
        List.generate(20 * 30 * 3 ~/ 2, (i) => i % 251),
      );
      final expected = OcrSmallTextInput.prepare(
        data,
        width: 20,
        height: 30,
        rowStride: 20,
        rotation: 270,
        view: OcrSmallTextView.lower,
        enhance: true,
      );
      final result = await OcrSmallTextInput.prepareOffThread(
        data,
        width: 20,
        height: 30,
        rowStride: 20,
        rotation: 270,
        view: OcrSmallTextView.lower,
        enhance: true,
      );
      expect(result.bytes, expected.bytes);
      expect(
        data,
        Uint8List.fromList(List.generate(20 * 30 * 3 ~/ 2, (i) => i % 251)),
      );
      result.clear();
      expect(result.bytes.every((b) => b == 0), isTrue);
    },
  );
  test('invalid input and over-budget native detail are rejected', () {
    for (final args in [
      (20, 30, 20, 45),
      (20, 30, 24, 0),
      (21, 30, 21, 0),
      (0, 30, 0, 0),
    ]) {
      expect(
        () => OcrSmallTextInput.prepare(
          Uint8List(900),
          width: args.$1,
          height: args.$2,
          rowStride: args.$3,
          rotation: args.$4,
          view: OcrSmallTextView.upper,
          enhance: false,
        ),
        throwsArgumentError,
      );
    }
    expect(
      () => OcrSmallTextInput.prepare(
        Uint8List(10),
        width: 20,
        height: 30,
        rowStride: 20,
        rotation: 0,
        view: OcrSmallTextView.upper,
        enhance: false,
      ),
      throwsArgumentError,
    );
    expect(
      () => OcrSmallTextInput.prepare(
        Uint8List(1922 * 1080 * 3 ~/ 2),
        width: 1922,
        height: 1080,
        rowStride: 1922,
        rotation: 0,
        view: OcrSmallTextView.nativeFull,
        enhance: false,
      ),
      throwsArgumentError,
    );
  });
}
