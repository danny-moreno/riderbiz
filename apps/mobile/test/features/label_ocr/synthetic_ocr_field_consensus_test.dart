import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_ocr_session.dart';
import 'package:riderbiz_mobile/features/label_ocr/synthetic_ocr_field_consensus.dart';

const _label = '''
RIDERBIZ PRUEBA SINTETICA
OPERADOR: ALFA
PAQUETE: SYN-000001
DESTINATARIO: PERSONA SINTETICA A
DIRECCION: VIA SINTETICA 12
LOCALIDAD: LOCALIDAD SINTETICA
PAIS: ES
CP: 00000
UNIDAD: 2 A
''';

String _without(String text, String key) =>
    text.replaceFirst(RegExp('^$key:.*\n', multiLine: true), '');

void main() {
  const parser = SyntheticLabelTextParser();
  final a = _without(_label, 'CP');
  final b = _without(_label, 'DESTINATARIO');
  late SyntheticOcrFieldConsensus consensus;

  SyntheticOcrConsensusResult? read(
    String? text,
    int time, {
    int rotation = 0,
  }) => consensus.observe(
    text == null ? null : parser.parse(text),
    nowMilliseconds: time,
    rotation: rotation,
  );

  setUp(() => consensus = SyntheticOcrFieldConsensus());

  test('each field needs two observations even when no frame is complete', () {
    expect(parser.parse(a).issues, isNotEmpty);
    expect(parser.parse(b).issues, isNotEmpty);
    expect(read(a, 0), isNull);
    expect(read(b, 400), isNull);
    expect(read(a, 800), isNull);
    final result = read(b, 1200);
    expect(result, isNotNull);
    expect(result!.draft.fields, parser.parse(_label).fields);
    expect(result.draft.issues, isEmpty);
    expect(result.observations, 4);
    expect(result.elapsedMilliseconds, 1200);
  });

  test('GLS partials keep the synthetic gate and independently verify the destination', () {
    final gls = File('test/fixtures/label_ocr/gls_synthetic_000003.txt')
        .readAsStringSync();
    final noPostcode = gls.replaceFirst('00000 LOCALIDAD SINTETICA', '');
    final noRecipient = gls.replaceFirst('PERSONA SINTETICA A', '');
    expect(read(noPostcode, 0), isNull);
    expect(read(noRecipient, 300), isNull);
    expect(read(noPostcode, 600), isNull);
    final result = read(noRecipient, 900);
    expect(result!.draft.fields, parser.parse(gls).fields);
    expect(result.draft.fields['CP'], '00000');
    expect(result.draft.fields['LOCALIDAD'], 'LOCALIDAD SINTETICA');
  });

  test('an unanchored partial read clears the existing candidate', () {
    expect(read(a, 0), isNull);
    expect(read(a, 200), isNull);
    expect(read(_without(b, 'PAQUETE'), 400), isNull);
    expect(read(b, 600), isNull);
    expect(read(a, 800), isNull);
  });

  test('different package references never share field votes', () {
    expect(read(a, 0), isNull);
    expect(read(a, 200), isNull);
    final other = b.replaceAll('SYN-000001', 'SYN-000002');
    expect(read(other, 400), isNull);
    expect(read(other, 600), isNull);
    expect(read(a, 800), isNull);
    expect(read(a, 1000), isNull);
  });

  test('a conflicting street restarts all fields, not just that field', () {
    expect(read(a, 0), isNull);
    expect(read(a, 200), isNull);
    final newA = a.replaceFirst('VIA SINTETICA 12', 'VIA SINTETICA 34');
    final newB = b.replaceFirst('VIA SINTETICA 12', 'VIA SINTETICA 34');
    expect(read(newB, 400), isNull);
    expect(read(newA, 600), isNull);
    expect(read(newB, 800), isNull);
    final result = read(newA, 1000);
    expect(result!.draft.fields['DIRECCION'], 'VIA SINTETICA 34');
    expect(result.observations, 4);
  });

  test('duplicate or ambiguous fields contribute no observations', () {
    expect(read(a, 0), isNull);
    expect(read(a, 200), isNull);
    expect(read('${_label}DIRECCION: VIA SINTETICA 34\n', 400), isNull);
    expect(read(b, 600), isNull);
    expect(read(a, 800), isNull);
    expect(read(_label.replaceFirst('ALFA', 'ALFA BETA'), 1000), isNull);
    expect(read(b, 1200), isNull);
    expect(read(a, 1400), isNull);
  });

  test('expired observations cannot complete a later candidate', () {
    expect(read(a, 0), isNull);
    expect(read(b, 400), isNull);
    expect(read(a, 800), isNull);
    expect(read(b, 2001), isNull);
    expect(read(a, 2100), isNull);
  });

  test('rotation changes invalidate all previous field observations', () {
    expect(read(a, 0), isNull);
    expect(read(b, 200), isNull);
    expect(read(a, 400), isNull);
    expect(read(b, 600, rotation: 90), isNull);
    expect(read(a, 800, rotation: 90), isNull);
  });

  test('an observed unit needs verification and is not silently omitted', () {
    expect(read(a, 0), isNull);
    expect(read(_without(b, 'UNIDAD'), 200), isNull);
    expect(read(_without(a, 'UNIDAD'), 400), isNull);
    expect(read(_without(b, 'UNIDAD'), 600), isNull);
    final result = read(a.replaceFirst('UNIDAD: 2 A', 'UNIDAD: 2A'), 800);
    expect(result!.draft.fields['UNIDAD'], '2 A');
  });

  test('clear and unreadable frames do not leak votes into a new trial', () {
    expect(read(a, 0), isNull);
    expect(read(b, 200), isNull);
    expect(read(a, 400), isNull);
    expect(read(null, 500), isNull);
    consensus.clear();
    expect(read(b, 600), isNull);
    expect(read(a, 800), isNull);
  });
}
