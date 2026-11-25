import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/real_label_probe_main.dart' show registeredOperatorFor;

// Danny, 24/11/2026: a registered operator read on the label is taken without
// asking; only an unregistered (or ambiguous) one opens the window.
void main() {
  const ops = [(id: 'G', name: 'GLS'), (id: 'A', name: 'Amazon'), (id: 'C', name: 'Correos Express')];
  test('registered operator is taken without asking', () {
    expect(registeredOperatorFor(ops, 'GLS', 'gls'), 'G');
    expect(registeredOperatorFor(ops, 'Amazon', 'amazon'), 'A');
  });
  test('unregistered operator still asks', () {
    expect(registeredOperatorFor(ops, 'Ecoscooting', 'ecoscooting'), isNull);
    expect(registeredOperatorFor(ops, 'Correos', 'correos'), isNull);
  });
  test('two DHL networks registered still ask', () {
    const dhl = [(id: 'E', name: 'DHL Express'), (id: 'P', name: 'DHL Parcel')];
    expect(registeredOperatorFor(dhl, 'DHL', 'dhl'), isNull);
  });
}
