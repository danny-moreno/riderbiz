import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/real_label_probe_main.dart' show labelLeftFrame, sameNearAddress;

// Tests 24/11/2026: a frame that only loses the CP is the same label (GLS was
// saved twice); a new label of the same address with another package code
// is a new label (the next Amazon was blocked).
void main() {
  const full = {'DIRECCION': 'x', 'CP': '00000', 'LOCALIDAD': 'y'};
  test('a frame that only lost the CP is still the same label', () {
    expect(labelLeftFrame({'DIRECCION': 'x'}, null, 'A:1'), isFalse);
  });
  test('a frame with no address field means the label left', () {
    expect(labelLeftFrame({}, null, 'A:1'), isTrue);
    expect(labelLeftFrame(null, null, null), isTrue);
  });
  test('same address with another package code is a new label', () {
    expect(labelLeftFrame(full, 'A:2', 'A:1'), isTrue);
    expect(labelLeftFrame(full, 'A:1', 'A:1'), isFalse);
    expect(labelLeftFrame(full, null, 'A:1'), isFalse);
  });
  test('same address with another operator is a new label', () {
    expect(labelLeftFrame(full, null, null, operator: 'correos_express', savedOperator: 'ecoscooting'), isTrue);
    expect(labelLeftFrame(full, null, null, operator: 'gls', savedOperator: 'gls'), isFalse);
  });
  test('same delivery point: same portal and street at most 2 letters apart (27/11/2026)', () {
    expect(sameNearAddress('Calle Mayor 12, 1D', 'CALLE MAYOR 12 1D'), isTrue);
    expect(sameNearAddress('Calle Maydr 12', 'Calle Mayor 12'), isTrue);
    expect(sameNearAddress('Calle Mayor 14', 'Calle Mayor 12'), isFalse);
    expect(sameNearAddress('Calle Navarreria 12', 'Calle Mayor 12'), isFalse);
  });
}
