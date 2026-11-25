import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/gls_synthetic_label_parser.dart';
import 'package:riderbiz_mobile/features/label_ocr/synthetic_ocr_gate_diagnostics.dart';

void main() {
  final fixture = File('test/fixtures/label_ocr/gls_synthetic_000003.txt')
      .readAsStringSync();
  const marker = 'FORMATO DE PRUEBA - SIN VALIDEZ PARA ENVIOS';
  const parser = GlsSyntheticLabelTextParser();

  test('reports a valid fixture without disclosing any field values', () {
    final report = SyntheticOcrGateDiagnostics.describe(fixture);
    expect(report, contains('gate=gls_valid '));
    expect(report, contains('gls_marker=true marker_words=7 '));
    expect(report, contains('operator_lines=1 reference_lines=1 '));
    expect(report, contains('recipient_lines=1 street_lines=1 '));
    expect(report, contains('destination_lines=1 country_lines=1'));
    expect(report, isNot(contains('SYN-000003')));
    expect(report, isNot(contains('PERSONA SINTETICA')));
    expect(report, isNot(contains('VIA SINTETICA')));
  });

  test('identifies the missing marker while the parser still rejects it', () {
    final text = fixture.replaceFirst(marker, '');
    final report = SyntheticOcrGateDiagnostics.describe(text);
    expect(report, contains('gate=marker_missing '));
    expect(report, contains('gls_marker=false '));
    expect(report, contains('reference_lines=1 recipient_lines=1 '));
    expect(() => parser.parse(text), throwsA(isA<FormatException>()));
  });

  test(
    'uses the parser decision for a wrapped marker with a typographic dash',
    () {
      final text = fixture.replaceFirst(
        marker,
        'FORMATO DE PRUEBA —\nSIN VALIDEZ PARA ENVÍOS',
      );
      expect(
        SyntheticOcrGateDiagnostics.describe(text),
        contains('gate=gls_valid '),
      );
      expect(parser.parse(text).fields, parser.parse(fixture).fields);
    },
  );

  test('distinguishes a fragmented operator from a missing marker', () {
    final text = fixture.replaceFirst(
      RegExp(r'^GLS$', multiLine: true),
      'G L S',
    );
    final report = SyntheticOcrGateDiagnostics.describe(text);
    expect(report, contains('gate=gls_structure '));
    expect(report, contains('gls_marker=true '));
    expect(report, contains('operator_lines=0 reference_lines=1 '));
    expect(() => parser.parse(text), throwsA(isA<FormatException>()));
  });

  test('does not turn two fixtures into a valid reading', () {
    final text = '$fixture\n$fixture';
    final report = SyntheticOcrGateDiagnostics.describe(text);
    expect(report, contains('gate=gls_structure '));
    expect(report, contains('operator_lines=2 reference_lines=2 '));
    expect(() => parser.parse(text), throwsA(isA<FormatException>()));
  });

  test('reports a missing destination separately from the template gate', () {
    final text = fixture.replaceFirst('00000 LOCALIDAD SINTETICA', '');
    final report = SyntheticOcrGateDiagnostics.describe(text);
    expect(report, contains('gate=gls_incomplete '));
    expect(report, contains('destination_lines=0 country_lines=1'));
    expect(parser.parse(text).issues, isNotEmpty);
  });

  test('bounds inspection of oversized input before matching it', () {
    final text = List.filled(8001, 'X').join();
    expect(
      SyntheticOcrGateDiagnostics.describe(text),
      'gate=text_limit chars=8001',
    );
  });

  test(
    'empty and arbitrary text produce only whitelisted diagnostic tokens',
    () {
      const allowedKeys = {
        'gate',
        'chars',
        'lines',
        'gls_marker',
        'marker_words',
        'visible_fixture_gate',
        'legacy_markers',
        'gls_tokens',
        'operator_lines',
        'reference_lines',
        'recipient_lines',
        'street_lines',
        'destination_lines',
        'country_lines',
      };
      const allowedValues = {
        'true',
        'false',
        'empty',
        'line_limit',
        'gls_valid',
        'gls_incomplete',
        'gls_structure',
        'visible_fixture_valid',
        'legacy_selected',
        'legacy_multiple',
        'marker_missing',
      };
      for (final text in [
        '',
        'NO_PUBLICAR=SECRETO\nSYN-000099\nVIA SINTETICA 999',
        fixture,
        fixture.replaceFirst(marker, ''),
        'RIDERBIZ PRUEBA SINTETICA\nOPERADOR: ALFA',
        List.filled(65, 'X').join('\n'),
      ]) {
        for (final enabled in [false, true]) {
          final report = SyntheticOcrGateDiagnostics.describe(
            text,
            allowVisibleFixtureGate: enabled,
          );
          expect(report, contains('visible_fixture_gate=$enabled'));
          expect(report, isNot(contains('NO_PUBLICAR')));
          expect(report, isNot(contains('SECRETO')));
          expect(report, isNot(contains('SYN-')));
          for (final token in report.split(' ')) {
            final pair = token.split('=');
            expect(pair, hasLength(2));
            expect(allowedKeys, contains(pair.first));
            expect(
              allowedValues.contains(pair.last) ||
                  RegExp(r'^[0-9]+$').hasMatch(pair.last),
              isTrue,
            );
          }
        }
      }
    },
  );
}
