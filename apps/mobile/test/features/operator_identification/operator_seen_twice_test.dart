import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';

// Danny, 01/12/2026: an operator seen twice on the same label, not in
// consecutive frames, counts when no other operator was seen.
void main() {
  final amazon = OperatorEvidenceResolver.resolve(text: 'AMAZON', visualBrands: const []);
  final gls = OperatorEvidenceResolver.resolve(text: 'GLS', visualBrands: const []);
  const none = OperatorEvidence();
  test('seen twice with frames without carrier in between', () {
    final c = OperatorEvidenceConsensus();
    expect(c.observe(amazon, frameId: 1, nowMilliseconds: 0), isFalse);
    expect(c.observe(none, frameId: 2, nowMilliseconds: 600), isFalse);
    expect(c.observe(none, frameId: 3, nowMilliseconds: 1200), isFalse);
    expect(c.observe(amazon, frameId: 4, nowMilliseconds: 2900), isTrue);
  });
  test('another operator seen on the label: no shortcut', () {
    final c = OperatorEvidenceConsensus();
    c.observe(amazon, frameId: 1, nowMilliseconds: 0);
    c.observe(gls, frameId: 2, nowMilliseconds: 600);
    expect(c.observe(amazon, frameId: 3, nowMilliseconds: 2900), isFalse);
  });
}
