// Operator logos in dim light (Danny, 02/12/2026): while a read address waits
// for its operator, the context image is taken in more detail.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_models/label_model.dart';
import 'package:riderbiz_mobile/features/label_ocr/guided_recipient_input.dart';

void main() {
  test('the detailed context image is larger; the usual one stays at 720 px', () {
    Uint8List frame() => Uint8List(1920 * 1080 * 3 ~/ 2);
    const region = LabelRegion(.06, .36, .88, .28);
    final usual = GuidedRecipientInput.prepare(frame(), width: 1920, height: 1080, rowStride: 1920,
        rotation: 90, region: region);
    final detail = GuidedRecipientInput.prepare(frame(), width: 1920, height: 1080, rowStride: 1920,
        rotation: 90, region: region, contextLongSide: 1280);
    expect(usual.operatorContext.width, 720);
    expect(detail.operatorContext.width, 1280);
    expect(detail.operatorContext.height, 720);
    expect(detail.recipient.width, usual.recipient.width);
    usual.clear();
    detail.clear();
  });
}
