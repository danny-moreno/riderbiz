import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_ocr_session.dart';
import 'package:riderbiz_mobile/features/label_ocr/synthetic_ocr_gate_diagnostics.dart';

void main() {
  const parser = SyntheticLabelTextParser();
  final fixture = File('test/fixtures/label_ocr/gls_synthetic_000003.txt')
      .readAsStringSync();
  const marker = 'FORMATO DE PRUEBA - SIN VALIDEZ PARA ENVIOS';

  for (final replacement in [
    'FORMATO DE PRUEBA-SIN VALIDEZ PARA ENVIOS',
    'FORMATO DE PRUEBA- SIN VALIDEZ PARA ENVIOS',
    'FORMATO DE PRUEBA -SIN VALIDEZ PARA ENVIOS',
    'FORMATO DE PRUEBA—SIN VALIDEZ PARA ENVIOS',
  ]) {
    test('recognizes complete marker with spacing: $replacement', () {
      final text = fixture.replaceFirst(marker, replacement);
      expect(parser.parse(text).fields, parser.parse(fixture).fields);
      expect(parser.parse(text).issues, isEmpty);
      expect(
        SyntheticOcrGateDiagnostics.describe(text),
        contains('gls_marker=true'),
      );
    });
  }

  test('a merged date and recipient line preserves the recipient alone', () {
    final text = fixture.replaceFirst(
      '26/10/2026\nPERSONA SINTETICA A',
      '26/10/2026 PERSONA SINTETICA A',
    );
    final draft = parser.parse(text);
    expect(draft.fields, parser.parse(fixture).fields);
    expect(draft.issues, isEmpty);
    expect(draft.fields['DESTINATARIO'], 'PERSONA SINTETICA A');
    expect(
      SyntheticOcrGateDiagnostics.describe(text),
      contains('recipient_lines=1'),
    );
  });

  test('a missing marker word is still rejected', () {
    final text = fixture.replaceFirst(
      marker,
      'FORMATO DE PRUEBA-SIN VALIDEZ ENVIOS',
    );
    expect(() => parser.parse(text), throwsA(isA<FormatException>()));
  });

  test('compact duplicated markers are still rejected', () {
    final text = fixture.replaceFirst(
      marker,
      'FORMATO DE PRUEBA-SIN VALIDEZ PARA ENVIOS',
    );
    expect(() => parser.parse('$text\n$text'), throwsA(isA<FormatException>()));
  });

  test('a recipient repeated with a date does not silently win', () {
    final draft = parser.parse('${fixture}26/10/2026 PERSONA SINTETICA B\n');
    expect(draft.fields.containsKey('DESTINATARIO'), isFalse);
    expect(
      draft.issues.any(
        (issue) => issue.startsWith('Campo repetido: DESTINATARIO.'),
      ),
      isTrue,
    );
  });

  test('the date cannot turn unsupported recipient text into a fixture', () {
    final text = fixture.replaceFirst(
      'PERSONA SINTETICA A',
      '26/10/2026 DESTINATARIO NO COMPATIBLE',
    );
    final draft = parser.parse(text);
    expect(draft.fields.containsKey('DESTINATARIO'), isFalse);
    expect(draft.issues, contains('Dato pendiente: DESTINATARIO.'));
  });
}
