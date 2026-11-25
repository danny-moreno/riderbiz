import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_ocr_session.dart';

void main() {
  const parser = SyntheticLabelTextParser();
  final fixture = File('test/fixtures/label_ocr/gls_synthetic_000003.txt')
      .readAsStringSync();
  const marker = 'FORMATO DE PRUEBA - SIN VALIDEZ PARA ENVIOS';
  for (final (description, replacement) in [
    ('wrapped marker', 'FORMATO DE PRUEBA -\nSIN VALIDEZ PARA ENVIOS'),
    ('typographic dash', 'FORMATO DE PRUEBA — SIN VALIDEZ PARA ENVIOS'),
    ('omitted dash', 'FORMATO DE PRUEBA SIN VALIDEZ PARA ENVIOS'),
  ]) {
    test('supports $description without changing label fields', () {
      final draft = parser.parse(fixture.replaceFirst(marker, replacement));
      expect(draft.issues, isEmpty);
      expect(draft.fields, parser.parse(fixture).fields);
    });
  }
  test('still rejects two wrapped synthetic markers', () {
    final text = fixture.replaceFirst(
      marker,
      'FORMATO DE PRUEBA\nSIN VALIDEZ PARA ENVIOS',
    );
    expect(() => parser.parse('$text\n$text'), throwsA(isA<FormatException>()));
  });
}
