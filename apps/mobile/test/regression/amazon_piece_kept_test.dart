// RB-QA-001 · Test 02/12/2026: the second of two Amazon labels for the same
// address was saved on a frame without its 2D code and asked «same
// package?». Synthetic address and codes only.
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';

void main() {
  test('the code confirmed on this label is kept for its next frames', () async {
    var now = 0;
    var sample = const TemplateOcrRead('');
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '', recognizeTemplateText: (_) async => sample,
      closePort: () async {}, clearFrame: (_) {}, rotationOf: (_) => 0,
      onChanged: () {}, nowMilliseconds: () => now);
    addTearDown(session.dispose);
    Future<RealLabelProbeSnapshot> read({String? suffix, int gap = 400}) async {
      now += gap;
      sample = TemplateOcrRead('PERSONA DE PRUEBA\nCALLE MAYOR 12 1D\n31610 VILLAVA', brandId: 'amazon',
          amazonModel01: suffix != null, amazonSuffix: suffix, recipientBlock: true, operatorTextOnly: true);
      await session.recognize(now);
      return session.latest!;
    }
    await read(suffix: '9957');
    final confirmed = await read(suffix: '9957');
    expect(confirmed.pieceKey, isNotNull);
    final noCode = await read();
    expect(noCode.pieceKey, confirmed.pieceKey);
    // Not after the label leaves (another label, same address).
    session.forgetCarrier();
    expect((await read()).pieceKey, isNot(confirmed.pieceKey));
    // Nor after 3 s.
    await read(suffix: '8212');
    final other = await read(suffix: '8212');
    expect((await read(gap: 3500)).pieceKey, isNot(other.pieceKey));
  });
}
