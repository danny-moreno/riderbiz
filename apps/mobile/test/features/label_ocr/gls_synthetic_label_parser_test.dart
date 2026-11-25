import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/continuous_label_ocr_session.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_ocr_session.dart';

String _fixture(int number) => File(
  'test/fixtures/label_ocr/gls_synthetic_${number.toString().padLeft(6, '0')}.txt',
).readAsStringSync();

void main() {
  const parser = SyntheticLabelTextParser();

  for (final (number, person, address, unit) in [
    (3, 'PERSONA SINTETICA A', 'VIA SINTETICA 12', '2 A'),
    (4, 'PERSONA SINTETICA B', 'VIA SINTETICA 34', '3 B'),
  ]) {
    test('extracts GLS synthetic PDF fixture $number', () {
      final draft = parser.parse(_fixture(number));
      expect(draft.issues, isEmpty);
      expect(draft.fields, {
        'OPERADOR': 'GLS',
        'PAQUETE': 'SYN-${number.toString().padLeft(6, '0')}',
        'DESTINATARIO': person,
        'DIRECCION': address,
        'UNIDAD': unit,
        'CP': '00000',
        'LOCALIDAD': 'LOCALIDAD SINTETICA',
        'PAIS': 'ES',
      });
      expect(draft.operatorIdentification.operatorId, 'OP-SYN-GLS');
    });
  }

  test('never substitutes sender or classification for the destination', () {
    final draft = parser.parse(
      _fixture(3).replaceFirst('VIA SINTETICA 12', ''),
    );
    expect(draft.fields.containsKey('DIRECCION'), isFalse);
    expect(draft.issues, contains('Dato pendiente: DIRECCION.'));
    expect(draft.fields.values, isNot(contains('VIA DE PRUEBA 99')));
    expect(draft.fields.values, isNot(contains('ZONA SINTETICA')));
    expect(draft.fields.values, isNot(contains('Z00')));
    expect(draft.fields, hasLength(7));
  });

  test('does not depend on PDF text block enumeration order', () {
    final lines = _fixture(3).trim().split('\n').reversed.join('\n');
    expect(parser.parse(lines).fields, parser.parse(_fixture(3)).fields);
  });

  test('supports logo and synthetic reference on the same OCR line', () {
    final text = _fixture(3).replaceFirst('GLS\nSYN-000003', 'GLS SYN-000003');
    final draft = parser.parse(text);
    expect(draft.issues, isEmpty);
    expect(draft.fields['PAQUETE'], 'SYN-000003');
  });

  test('rejects conflicting references without selecting either', () {
    final draft = parser.parse('${_fixture(3)}\nSYN-000004');
    expect(draft.fields.containsKey('PAQUETE'), isFalse);
    expect(
      draft.issues.any((issue) => issue.startsWith('Campo repetido: PAQUETE.')),
      isTrue,
    );
  });

  test('rejects two labels and a missing synthetic marker', () {
    for (final text in [
      '${_fixture(3)}\n${_fixture(4)}',
      _fixture(3)
          .replaceFirst('FORMATO DE PRUEBA - SIN VALIDEZ PARA ENVIOS', ''),
    ]) {
      expect(
        () => parser.parse(text),
        throwsA(
          isA<FormatException>().having(
            (error) => error.source,
            'source',
            isNull,
          ),
        ),
      );
    }
  });

  test('unsupported recipient text cannot become a complete fixture', () {
    final draft = parser.parse(
      _fixture(3)
          .replaceFirst('PERSONA SINTETICA A', 'DESTINATARIO NO COMPATIBLE')
          .replaceFirst('VIA SINTETICA 12', 'DIRECCION NO COMPATIBLE'),
    );
    expect(draft.fields.containsKey('DESTINATARIO'), isFalse);
    expect(draft.fields.containsKey('DIRECCION'), isFalse);
    expect(
      draft.issues,
      containsAll([
        'Dato pendiente: DESTINATARIO.',
        'Dato pendiente: DIRECCION.',
      ]),
    );
  });

  test(
    'an isolated routing postcode cannot fill a missing destination postcode',
    () {
      final draft = parser.parse(
        _fixture(3)
            .replaceFirst('00000 LOCALIDAD SINTETICA', 'LOCALIDAD SINTETICA'),
      );
      expect(draft.fields.containsKey('CP'), isFalse);
      expect(draft.fields.containsKey('LOCALIDAD'), isFalse);
      expect(draft.issues, isNotEmpty);
    },
  );

  test('an altered fixture postcode is not silently corrected', () {
    final draft = parser.parse(
      _fixture(
        3,
      ).replaceFirst('00000 LOCALIDAD SINTETICA', '99999 LOCALIDAD SINTETICA'),
    );
    expect(draft.fields['CP'], '99999');
    expect(draft.issues, isNotEmpty);
  });

  test('conflicting optional units require review', () {
    final draft = parser.parse('${_fixture(3)}\nUNIDAD: 3 B');
    expect(draft.fields.containsKey('UNIDAD'), isFalse);
    expect(
      draft.issues.any((issue) => issue.startsWith('Campo repetido: UNIDAD.')),
      isTrue,
    );
  });

  test(
    'continuous GLS reading confirms once then accepts the next label',
    () async {
      final recognizer = _Recognizer(_fixture(3));
      final session = ContinuousLabelOcrSession(recognizer);
      addTearDown(session.dispose);
      LabelOcrFrame frame() => LabelOcrFrame(
        bytes: Uint8List.fromList([1, 2, 3, 4, 5, 6]),
        width: 2,
        height: 2,
        bytesPerRow: 2,
        rotation: 0,
        format: LabelFrameFormat.nv21,
      );
      final first = frame();
      await session.recognize(first);
      expect(first.bytes, everyElement(0));
      expect(session.acceptedCount, 0);
      await session.recognize(frame());
      expect(session.confirmation?.fields['PAQUETE'], 'SYN-000003');
      expect(session.acceptedCount, 1);
      await session.recognize(frame());
      await session.recognize(frame());
      expect(session.acceptedCount, 1);
      recognizer.text = _fixture(4);
      await session.recognize(frame());
      expect(session.acceptedCount, 1);
      await session.recognize(frame());
      expect(session.acceptedCount, 2);
      expect(session.confirmation?.fields['PAQUETE'], 'SYN-000004');
    },
  );
}

class _Recognizer implements LabelTextRecognitionPort {
  _Recognizer(this.text);
  String text;

  @override
  Future<String> recognize(LabelOcrFrame frame) async => text;

  @override
  Future<void> close() async {}
}
