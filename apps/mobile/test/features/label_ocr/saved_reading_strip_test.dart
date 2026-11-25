import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/saved_reading_strip.dart';

// Danny, 24/11/2026: «Leído» shows operator, portal, floor and zone, with no
// warning line. Synthetic address only.
void main() {
  testWidgets('strip shows operator, portal, floor and zone', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SavedReadingStrip(
        operatorLabel: 'GLS (Logisfashion)', street: 'Calle Ejemplo, 7, 1D', zoneName: 'A'))));
    expect(find.text('Leído · GLS (Logisfashion)'), findsOneWidget);
    expect(find.text('Portal 7 · Piso 1D · Zona A'), findsOneWidget);
    expect(find.textContaining('Revisa'), findsNothing);
  });
  test('missing parts are left out', () {
    expect(SavedReadingStrip.details('Calle Ejemplo 7', 'B'), 'Portal 7 · Zona B');
  });
}
