import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/guided_recipient_reader.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_text_observation.dart';

// Test 27/11/2026: a CTT label framed with its sender block gave the sender's
// address. With a «DESTINATARIO» heading only the recipient block is read.
// Synthetic addresses only.
void main() {
  OcrTextLine line(String t, double top) => OcrTextLine(t, left: 10, top: top, right: 300, bottom: top + 20);
  OcrTextObservation obs(List<OcrTextLine> lines) =>
      OcrTextObservation(text: lines.map((l) => l.text).join('\n'), lines: lines);

  test('sender above the DESTINATARIO heading is left out', () {
    final o = recipientSideOnly(obs([
      line('REMITENTE', 0), line('TIENDA EJEMPLO SL', 25), line('CALLE ORIGEN 1', 50), line('28001 MADRID', 75),
      line('DESTINATARIO', 110), line('PERSONA PRUEBA', 135), line('CALLE MAYOR 12', 160), line('31610 VILLAVA', 185),
    ]));
    expect(o.text, isNot(contains('MADRID')));
    expect(o.text, contains('31610 VILLAVA'));
    expect(o.text, isNot(contains('DESTINATARIO')));
  });

  test('a sender block below the recipient is left out too', () {
    final o = recipientSideOnly(obs([
      line('DESTINATARIO: PERSONA PRUEBA', 0), line('CALLE MAYOR 12', 25), line('31610 VILLAVA', 50),
      line('REMITENTE', 90), line('CALLE ORIGEN 1', 115), line('28001 MADRID', 140),
    ]));
    expect(o.text, contains('PERSONA PRUEBA'));
    expect(o.text, isNot(contains('MADRID')));
  });

  test('without a heading nothing changes', () {
    final input = obs([line('PERSONA PRUEBA', 0), line('CALLE MAYOR 12', 25), line('31610 VILLAVA', 50)]);
    expect(identical(recipientSideOnly(input), input), isTrue);
  });

  test('only a sender heading in the frame: its block is not read (27/11/2026)', () {
    final o = recipientSideOnly(obs([
      line('PERSONA PRUEBA', 0), line('CALLE MAYOR 12', 25), line('31610 VILLAVA', 50),
      line('REMITENTE', 90), line('CALLE ORIGEN 1', 115), line('28001 MADRID', 140),
    ]));
    expect(o.text, contains('31610'));
    expect(o.text, isNot(contains('MADRID')));
  });

  test('box framed on the sender while the view shows the recipient block', () {
    final view = obs([
      line('TIENDA EJEMPLO SL', 0), line('CALLE ORIGEN 1', 25), line('28001 MADRID', 50),
      line('DESTINATARIO', 90), line('PERSONA PRUEBA', 115), line('CALLE MAYOR 12', 140), line('31610 VILLAVA', 165),
    ]);
    expect(senderFramed('TIENDA EJEMPLO SL\nCALLE ORIGEN 1\n28001 MADRID', view), isTrue);
    expect(senderFramed('PERSONA PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA', view), isFalse);
    // No heading in the view: no guard (two postcodes still leave it in doubt).
    expect(senderFramed('CALLE ORIGEN 1\n28001 MADRID', obs([line('28001 MADRID', 0), line('31610 VILLAVA', 30)])), isFalse);
  });

  test('«ORIGEN:» block just above the recipient (GLS via Logisfashion layout)', () {
    final o = recipientSideOnly(obs([
      line('ORIGEN: TIENDA EJEMPLO', 0), line('PARCELA 1 SECTOR IND. EJEMPLO', 25), line('19001 GUADALAJARA', 50),
      line('ESPAÑA', 75), line('PERSONA PRUEBA', 110), line('CALLE MAYOR 12 1D', 135), line('NAVARRA', 160),
    ]));
    expect(o.text, isNot(contains('19001')));
    expect(o.text, isNot(contains('PARCELA')));
    expect(o.text, contains('CALLE MAYOR 12 1D'));
    expect(o.text, contains('PERSONA PRUEBA'));
  });

  test('a carrier mark of a label beside it is not read (01/12/2026)', () {
    OcrTextLine at(String t, double left, double top) => OcrTextLine(t, left: left, top: top, right: left + 200, bottom: top + 20);
    final view = OcrTextObservation(text: '', lines: [
      at('amazon', 10, 0), at('PERSONA PRUEBA', 10, 60), at('CALLE MAYOR 12', 10, 85), at('31610 VILLAVA', 10, 110),
      at('DHL PARCEL CONNECT', 600, 0), at('PERSONA PRUEBA', 600, 60), // the DHL label beside it
    ]);
    final near = sameLabelText(view, 'CALLE MAYOR 12\n31610 VILLAVA');
    expect(near, contains('amazon'));
    expect(near, isNot(contains('DHL')));
    expect(sameLabelText(view, 'CALLE QUE NO ESTA 1'), isEmpty);
  });

  test('on the phone the box is masked: the label is located by the box itself (01/12/2026)', () {
    OcrTextLine at(String t, double left, double top) => OcrTextLine(t, left: left, top: top, right: left + 120, bottom: top + 14);
    // Context image 405x720 upright; the recipient box is blank in it.
    final view = OcrTextObservation(text: '', lines: [
      at('GLS', 60, 40), at('ECOSCOOTING', 160, 80),
      at('DHL PARCEL', 300, 700), // another package's mark, far below
    ]);
    const box = (left: 40.0, top: 260.0, right: 360.0, bottom: 380.0);
    final near = sameLabelText(view, 'CALLE MAYOR 12\n31610 VILLAVA', box: box);
    expect(near, contains('GLS'));
    expect(near, contains('ECOSCOOTING'));
    expect(near, isNot(contains('DHL')));
    // Without the box and without the address in the view: nothing counts.
    expect(sameLabelText(view, 'CALLE MAYOR 12'), isEmpty);
  });
}
