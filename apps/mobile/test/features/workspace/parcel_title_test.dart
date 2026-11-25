import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/parcel_workflow.dart';

void main() {
  test('a package is shown by its portal and floor, never by an internal id', () {
    expect(parcelTitle({'id': 'OCR-fa269e9a78c4', 'address': 'Calle Mayor, nº7 1D'}), 'Portal 7 · 1D');
    expect(parcelTitle({'id': 'OCR-1', 'address': 'Calle Mayor 12'}), 'Portal 12');
    expect(parcelTitle({'id': 'OCR-1', 'address': 'Calle Mayor'}), 'Paquete');
    expect(parcelTitle({'id': 'OCR-1'}), isNot(contains('OCR')));
    expect(parcelTitle({'address': 'Calle Mayor 7 1D', 'visibleBrand': 'Ecoscooting (Cainiao)'}),
        'Portal 7 · 1D · Ecoscooting (Cainiao)');
    expect(parcelTitle({'address': 'Calle Mayor 7', 'carrierName': 'GLS'}), 'Portal 7 · GLS');
    // Saved earlier with the old format: shown the same way everywhere.
    expect(parcelTitle({'address': 'Calle Mayor 7', 'visibleBrand': 'GLS · vía Logisfashion'}),
        'Portal 7 · GLS (Logisfashion)');
  });

  test('the operator is named only when the stop mixes several operators', () {
    expect(parcelTitle({'address': 'Calle Mayor 7 2B', 'visibleBrand': 'Correos Express · elegido'},
        withOperator: false), 'Portal 7 · 2B');
    expect(severalOperators([
      {'visibleBrand': 'Correos Express · elegido'}, {'carrierName': 'Correos Express'},
      {'visibleBrand': 'Correos Express (Logisfashion)'},
    ]), isFalse);
    expect(severalOperators([{'visibleBrand': 'GLS'}, {'visibleBrand': 'SEUR'}]), isTrue);
    expect(severalOperators([{'visibleBrand': 'GLS'}]), isFalse);
    expect(parcelOperator({'visibleBrand': 'Correos Express · elegido'}), 'Correos Express');
    expect(parcelOperator({'visibleBrand': 'GLS · vía Logisfashion'}), 'GLS (Logisfashion)');
  });
}
