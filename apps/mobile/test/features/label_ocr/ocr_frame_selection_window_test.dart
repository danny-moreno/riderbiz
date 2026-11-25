import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_ocr_session.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_frame_selection_window.dart';

LabelOcrFrame _frame({
  bool contrast = false,
  int rotation = 0,
  int chroma = 128,
}) {
  const width = 32;
  const height = 32;
  final bytes = Uint8List(width * height * 3 ~/ 2);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      bytes[y * width + x] = contrast ? ((x + y).isEven ? 32 : 224) : 128;
    }
  }
  bytes.fillRange(width * height, bytes.length, chroma);
  return LabelOcrFrame(
    bytes: bytes,
    width: width,
    height: height,
    bytesPerRow: width,
    rotation: rotation,
    format: LabelFrameFormat.nv21,
  );
}

void main() {
  test('keeps the stronger luminance contrast and wipes the losing buffer', () {
    final window = OcrFrameSelectionWindow();
    final soft = _frame();
    final stronger = _frame(contrast: true);
    window.offer(soft);
    window.offer(stronger);
    expect(soft.bytes, everyElement(0));
    expect(window.takeBest(), same(stronger));
    expect(stronger.bytes, isNot(everyElement(0)));
    stronger.clear();
    expect(window.sampleCount, 0);
  });

  test('bounds each window to three samples and wipes later candidates', () {
    final window = OcrFrameSelectionWindow();
    final first = _frame();
    window.offer(first);
    for (var index = 0; index < 2; index++) {
      final next = _frame();
      window.offer(next);
      expect(next.bytes, everyElement(0));
    }
    expect(window.canAcceptFrame, isFalse);
    final late = _frame(contrast: true);
    window.offer(late);
    expect(late.bytes, everyElement(0));
    expect(window.takeBest(), same(first));
    first.clear();
  });

  test('clear discards pending image ownership and resets the window', () {
    final window = OcrFrameSelectionWindow();
    final pending = _frame();
    window.offer(pending);
    window.clear();
    expect(pending.bytes, everyElement(0));
    expect(window.takeBest(), isNull);
    expect(window.canAcceptFrame, isTrue);
  });

  test('orientation changes discard the previous geometry', () {
    final window = OcrFrameSelectionWindow();
    final old = _frame(contrast: true);
    window.offer(old);
    expect(
      window.matchesGeometry(width: 32, height: 32, rotation: 90),
      isFalse,
    );
    final rotated = _frame(rotation: 90);
    window.offer(rotated);
    expect(old.bytes, everyElement(0));
    expect(window.sampleCount, 1);
    expect(window.takeBest(), same(rotated));
    rotated.clear();
  });

  test('chroma changes do not masquerade as sharper text', () {
    final window = OcrFrameSelectionWindow();
    final first = _frame(chroma: 0);
    final changedChroma = _frame(chroma: 255);
    window.offer(first);
    window.offer(changedChroma);
    expect(changedChroma.bytes, everyElement(0));
    expect(window.takeBest(), same(first));
    first.clear();
  });
}
