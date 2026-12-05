// Seguimiento visual de la lectura (Danny, 01/12/2026). Synthetic text only.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_models/label_model.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_text_observation.dart';
import 'package:riderbiz_mobile/features/label_ocr/text_tracking.dart';
import 'package:riderbiz_mobile/features/label_ocr/text_tracking_overlay.dart';

OcrTextLine _at(String t, double left, double top, {double w = 200}) =>
    OcrTextLine(t, left: left, top: top, right: left + w, bottom: top + 20);

void main() {
  test('street and postcode lines are marked inside the box; the name line never is', () {
    final address = OcrTextObservation(text: '', lines: [
      _at('PERSONA DE PRUEBA', 0, 0), _at('CALLE MAYOR 12 1D', 0, 40), _at('31610 VILLAVA', 0, 80),
    ]);
    const region = LabelRegion(.1, .4, .8, .2);
    final marks = addressMarks(address, region: region, width: 400, height: 100);
    expect(marks.map((m) => m.kind), [TextMarkKind.street, TextMarkKind.place]);
    final street = marks.first.rect;
    expect(street.left, closeTo(.1, 1e-9));
    expect(street.top, closeTo(.4 + .4 * .2, 1e-9));
    expect(street.right, closeTo(.1 + .5 * .8, 1e-9));
    for (final m in marks) {
      expect(region.contains(m.rect.left, m.rect.top) && region.contains(m.rect.right, m.rect.bottom), isTrue);
    }
  });

  test('reference rows and lines above the street are never outlined', () {
    final address = OcrTextObservation(text: '', lines: [
      _at('PERSONA 2', 0, 0), _at('AVENIDA PRUEBA 7', 0, 30), _at('ES123456789 8212', 0, 60), _at('31610 VILLAVA', 0, 90),
    ]);
    final marks = addressMarks(address, region: const LabelRegion(0, 0, 1, 1), width: 400, height: 120);
    expect(marks.map((m) => m.kind), [TextMarkKind.street, TextMarkKind.place]);
    expect(marks.first.rect.top, closeTo(30 / 120, 1e-9));
  });

  test('without a postcode in the box (GLS) the street is still outlined', () {
    final address = OcrTextObservation(text: '', lines: [_at('PERSONA DE PRUEBA', 0, 0), _at('CALLE MAYOR 12', 0, 30)]);
    final marks = addressMarks(address, region: const LabelRegion(0, 0, 1, 1), width: 400, height: 60);
    expect(marks.map((m) => m.kind), [TextMarkKind.street]);
  });

  test('only the carrier mark of the label being read is outlined', () {
    final lines = [_at('GLS', 60, 40, w: 60), _at('PEDIDO 2041', 60, 70)];
    final marks = operatorMarks(lines, width: 400, height: 800);
    expect(marks, hasLength(1));
    expect(marks.single.kind, TextMarkKind.operator);
    expect(marks.single.rect.left, closeTo(60 / 400, 1e-9));
  });

  test('upright size swaps sides when the camera is turned', () {
    expect(uprightSize(720, 405, 90), (w: 405.0, h: 720.0));
    expect(uprightSize(720, 405, 0), (w: 720.0, h: 405.0));
  });

  test('street outline turns amber while a word is in doubt', () {
    expect(TextTrackingPainter.colorOf(TextMarkKind.street, streetInDoubt: true), TextTrackingPainter.amber);
    expect(TextTrackingPainter.colorOf(TextMarkKind.street), isNot(TextTrackingPainter.amber));
  });

  testWidgets('the three dots say what is still missing', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(
        child: ReadingDots(address: true, postcode: false, operator: true)))));
    expect(find.text('Dirección'), findsOneWidget);
    expect(find.text('CP'), findsOneWidget);
    expect(find.text('Operador'), findsOneWidget);
    expect(find.bySemanticsLabel('Dirección leída, CP pendiente, operador leído'), findsOneWidget);
  });
}
