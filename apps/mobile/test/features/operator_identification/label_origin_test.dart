import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';

// Danny, 24/11/2026: the relation «Ecoscooting (Cainiao)» stays for the label
// even in frames where the small Cainiao mark is not read.
void main() {
  test('origin seen once is shown with the operator', () {
    final withOrigin = OperatorEvidenceResolver.resolve(text: 'ECOSCOOTING\nLP00512345678901', visualBrands: const []);
    expect(withOrigin.label, 'Ecoscooting (Cainiao)');
    final alone = OperatorEvidenceResolver.resolve(text: 'ECOSCOOTING', visualBrands: const []);
    expect(alone.label, 'Ecoscooting');
    expect(alone.withVia(withOrigin.via!).label, 'Ecoscooting (Cainiao)');
  });
}
