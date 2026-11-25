import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';

// DEC-2026-009 and Danny 24/11/2026: packages for one address are told apart
// by the code printed around it; another reference number is the fallback.
// Synthetic codes only; only a fingerprint is kept.
void main() {
  test('UPU S10 code needs a right check digit', () {
    expect(upuS10Valid('47312482', '9'), isTrue); // RR473124829GB (UPU example)
    expect(printedPieceKey('RR473124829GB'), startsWith('T:h'));
    expect(printedPieceKey('RR473124828GB'), isNot(startsWith('T:')));
  });

  test('Cainiao LP code', () {
    expect(printedPieceKey('LP00512345678901'), startsWith('T:h'));
  });

  test('another reference number when no package code is read', () {
    final a = printedPieceKey('REF 7Z00123456\nCalle Mayor 7');
    final b = printedPieceKey('REF 7Z00123457\nCalle Mayor 7');
    expect(a, startsWith('X:h'));
    expect(a, isNot(b));
    expect(printedPieceKey('REF 7Z00123456\nOtra linea'), a);
  });

  test('phones, tax ids and dates are never a reference', () {
    expect(printedPieceKey('Tel 612345678'), isNull);
    expect(printedPieceKey('0034612345678'), isNull);
    expect(printedPieceKey('B12345678'), isNull);
    expect(printedPieceKey('12345678Z'), isNull);
    expect(printedPieceKey('20261124'), isNull);
  });

  test('the code itself is never stored', () {
    final key = printedPieceKey('GLS. 43001340749371')!;
    expect(key.contains('43001340749371'), isFalse);
    expect(RegExp(r'^T:h[0-9a-f]{16}$').hasMatch(key), isTrue);
  });

}
