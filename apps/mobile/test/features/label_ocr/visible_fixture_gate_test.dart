import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/gls_synthetic_label_parser.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_ocr_session.dart';
import 'package:riderbiz_mobile/features/label_ocr/continuous_label_ocr_session.dart';
import 'package:riderbiz_mobile/features/label_ocr/synthetic_ocr_gate_diagnostics.dart';

void main() {
  const parser = GlsSyntheticLabelTextParser();
  final original = File('test/fixtures/label_ocr/gls_synthetic_000003.txt')
      .readAsStringSync();
  final visible = original.replaceFirst(
    'FORMATO DE PRUEBA - SIN VALIDEZ PARA ENVIOS\n',
    '',
  );

  test('default parser still rejects a missing print marker', () {
    expect(parser.supports(visible), isFalse);
    expect(() => parser.parse(visible), throwsFormatException);
    expect(
      () => const SyntheticLabelTextParser().parse(visible),
      throwsFormatException,
    );
  });
  for (final printMarker in [
    '',
    'FORMATO DE PRUEBA SIN',
    'PRUEBA SIN VALIDEZ PARA ENVIOS',
  ]) {
    test(
      'complete synthetic data authorizes only the explicit route: $printMarker',
      () {
        final text = '$visible\n$printMarker';
        expect(
          parser.parseVisibleFixture(text).fields,
          parser.parse(original).fields,
        );
        expect(
          const SyntheticLabelTextParser()
              .parseForSyntheticValidation(text)
              .fields,
          const SyntheticLabelTextParser().parse(original).fields,
        );
        expect(
          SyntheticOcrGateDiagnostics.describe(text),
          contains('gate=marker_missing'),
        );
        final enabled = SyntheticOcrGateDiagnostics.describe(
          text,
          allowVisibleFixtureGate: true,
        );
        expect(enabled, contains('gate=visible_fixture_valid'));
        expect(enabled, contains('gls_marker=false'));
        expect(enabled, isNot(contains('PERSONA SINTETICA A')));
      },
    );
  }
  for (final line in [
    'GLS',
    'SYN-000003',
    'PERSONA SINTETICA A',
    'VIA SINTETICA 12',
    '00000 LOCALIDAD SINTETICA',
    'ES',
  ]) {
    test('visible gate never supplies missing line $line', () {
      final text = visible.replaceFirst('$line\n', '');
      expect(() => parser.parseVisibleFixture(text), throwsFormatException);
    });
  }
  for (final change in <String, String>{
    'SYN-000003': '123456789',
    'PERSONA SINTETICA A': 'PERSONA REAL',
    'VIA SINTETICA 12': 'CALLE MAYOR 12',
    '00000 LOCALIDAD SINTETICA': '31001 PAMPLONA',
    'ES\n': 'FR\n',
  }.entries) {
    test('non-synthetic value is rejected: ${change.key}', () {
      expect(
        () => parser.parseVisibleFixture(
          visible.replaceFirst(change.key, change.value),
        ),
        throwsFormatException,
      );
    });
  }
  for (final extra in [
    'SYN-000004',
    'PERSONA SINTETICA B',
    'VIA SINTETICA 34',
    'ES',
    '00000 LOCALIDAD SINTETICA',
    'UNIDAD: 3 B',
  ]) {
    test('repeated or contradictory field never authorizes: $extra', () {
      expect(
        () => parser.parseVisibleFixture('$visible\n$extra'),
        throwsFormatException,
      );
    });
  }
  test(
    'two notices or two labels remain rejected even in the explicit route',
    () {
      expect(
        () => parser.parseVisibleFixture(
          '$original\nFORMATO DE PRUEBA - SIN VALIDEZ PARA ENVIOS',
        ),
        throwsFormatException,
      );
      expect(
        () => parser.parseVisibleFixture('$visible\n$visible'),
        throwsFormatException,
      );
      expect(
        () => const SyntheticLabelTextParser().parseForSyntheticValidation(
          '$original\n$original',
        ),
        throwsFormatException,
      );
    },
  );
  test('blank input, mixed templates and excessive input remain rejected', () {
    for (final text in [
      '',
      '$visible\nRIDERBIZ PRUEBA SINTETICA',
      'x' * 8001,
      '$visible${'\nextra' * 65}',
    ]) {
      expect(() => parser.parseVisibleFixture(text), throwsFormatException);
    }
  });
  test(
    'session needs two consistent observations and both build switches',
    () async {
      const enabled =
          bool.fromEnvironment('ENABLE_SYNTHETIC_OCR') &&
          bool.fromEnvironment('OCR_VISIBLE_FIXTURE_GATE');
      final recognizer = _Recognizer(visible);
      final session = ContinuousLabelOcrSession(recognizer);
      addTearDown(session.dispose);
      LabelOcrFrame frame() => LabelOcrFrame(
        bytes: Uint8List(6),
        width: 2,
        height: 2,
        bytesPerRow: 2,
        rotation: 0,
        format: LabelFrameFormat.nv21,
      );
      await session.recognize(frame());
      expect(session.acceptedCount, 0);
      await session.recognize(frame());
      expect(session.acceptedCount, enabled ? 1 : 0);
      await session.recognize(frame());
      expect(session.acceptedCount, enabled ? 1 : 0);
      recognizer.text = visible.replaceAll('SYN-000003', 'SYN-000004');
      await session.recognize(frame());
      expect(session.acceptedCount, enabled ? 1 : 0);
      await session.recognize(frame());
      expect(session.acceptedCount, enabled ? 2 : 0);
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
