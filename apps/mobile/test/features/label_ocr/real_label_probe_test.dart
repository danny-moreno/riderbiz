import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';

const example =
    'Persona Ejemplo\nCalle Roble 4, 2 B\n'
    'ES760798 8212\nVilla Ejemplo Navarra\n31001\nLIQUID\n'
    '06/09 CYCLE 1\n0.99 kgs\nAb4sD6Kpz\n5/3071';

void main() {
  test('distant blocks are not silently assembled into an address', () {
    final draft = RealLabelProbeParser.parse(
      'Calle Roble 4\n${List.filled(8, 'CYCLE 1').join('\n')}\n31001 Villa Ejemplo',
    );
    expect(draft.hasAddress, isFalse);
  });

  test(
    'confirmed address stays confirmed while fresh matching reads continue',
    () {
      final c = RealLabelProbeConsensus();
      final d = RealLabelProbeParser.parse(example);
      c.observe(d, nowMilliseconds: 0, rotation: 90);
      expect(c.observe(d, nowMilliseconds: 500, rotation: 90), isTrue);
      for (var time = 1000; time < 5000; time += 500) {
        expect(c.observe(d, nowMilliseconds: time, rotation: 90), isTrue);
      }
      expect(c.observe(d, nowMilliseconds: 7000, rotation: 90), isFalse);
    },
  );

  test('real-style text needs no synthetic marker and remains unchanged', () {
    final draft = RealLabelProbeParser.parse(example);
    expect(draft.hasAddress, isTrue);
    expect(draft.fields['DIRECCION'], 'Calle Roble 4, 2 B');
    expect(draft.fields['CP'], '31001');
    expect(draft.fields['LOCALIDAD'], 'Villa Ejemplo Navarra');
    expect(draft.fields['DESTINATARIO_CANDIDATO'], 'Persona Ejemplo');
    expect(draft.rawText, example);
    expect(draft.fields.containsKey('OPERADOR'), isFalse);
    expect(draft.fields.containsKey('PAQUETE'), isFalse);
    expect(draft.fields.containsKey('MARCA_TEXTO'), isFalse);
  });

  test('postal code on same line as locality', () {
    final d = RealLabelProbeParser.parse('C/ Árbol 7\n31001 Villa Ejemplo');
    expect(d.hasAddress, isTrue);
    expect(d.fields['LOCALIDAD'], 'Villa Ejemplo');
  });

  test('two postcodes or streets require manual review', () {
    for (final extra in ['\n28001 Otra Ciudad', '\nCalle Sauce 9']) {
      final d = RealLabelProbeParser.parse(example + extra);
      expect(d.ambiguous, isTrue);
      expect(d.hasAddress, isFalse);
      expect(d.addressKey, isNull);
    }
  });

  test('embedded routing digits, dates and mass do not become postcodes', () {
    for (final s in [
      'ES31001ABC',
      '1233100199',
      '0.99 kgs',
      '06/09',
      '00000',
      '99001',
    ]) {
      expect(RealLabelProbeParser.parse(s).fields.containsKey('CP'), isFalse);
    }
  });

  test(
    'brand text never establishes last-mile operator or parcel identity',
    () {
      final d = RealLabelProbeParser.parse('$example\nAMAZON');
      expect(d.fields['MARCA_TEXTO'], 'Amazon');
      expect(d.fields.containsKey('OPERADOR'), isFalse);
      expect(d.fields.containsKey('PAQUETE'), isFalse);
      expect(
        RealLabelProbeParser.parse('CYCLE 1\nOCB4\nAb4sD6Kpz').fields,
        isEmpty,
      );
    },
  );

  test('unreadable street is left missing, never reconstructed', () {
    final d = RealLabelProbeParser.parse(
      example.replaceFirst('Calle Roble', 'C?ll? R?bl?'),
    );
    expect(d.hasAddress, isFalse);
    expect(d.fields.containsKey('DIRECCION'), isFalse);
  });

  test('ambiguous locality neighbors are left pending', () {
    final d = RealLabelProbeParser.parse(
      'Calle Roble 4\nVilla Uno\n31001\nVilla Dos',
    );
    expect(d.fields.containsKey('LOCALIDAD'), isFalse);
    expect(d.hasAddress, isFalse);
  });

  test('oversized OCR output is bounded', () {
    expect(
      () => RealLabelProbeParser.parse(List.filled(16001, 'a').join()),
      throwsFormatException,
    );
    expect(
      () => RealLabelProbeParser.parse(List.filled(161, 'a').join('\n')),
      throwsFormatException,
    );
  });

  test('two consistent full observations confirm the address', () {
    final c = RealLabelProbeConsensus();
    final d = RealLabelProbeParser.parse(example);
    expect(c.observe(d, nowMilliseconds: 100, rotation: 90), isFalse);
    expect(c.observe(d, nowMilliseconds: 450, rotation: 90), isTrue);
    expect(c.confirmationMilliseconds, 350);
  });

  test('partial frames are not joined into a complete observation', () {
    final c = RealLabelProbeConsensus();
    final noPostal = RealLabelProbeParser.parse(
      example.replaceFirst('31001', ''),
    );
    final noStreet = RealLabelProbeParser.parse(
      example.replaceFirst('Calle Roble 4, 2 B', ''),
    );
    expect(c.observe(noPostal, nowMilliseconds: 0, rotation: 90), isFalse);
    expect(c.observe(noStreet, nowMilliseconds: 300, rotation: 90), isFalse);
  });

  test(
    'contradiction, rotation, stale window and backwards time reset consensus',
    () {
      final d = RealLabelProbeParser.parse(example);
      for (final scenario in ['changed', 'rotation', 'stale', 'clock']) {
        final c = RealLabelProbeConsensus();
        expect(c.observe(d, nowMilliseconds: 100, rotation: 90), isFalse);
        final second = scenario == 'changed'
            ? RealLabelProbeParser.parse(example.replaceFirst('Roble', 'Sauce'))
            : d;
        expect(
          c.observe(
            second,
            nowMilliseconds: scenario == 'stale'
                ? 2201
                : scenario == 'clock'
                ? 90
                : 300,
            rotation: scenario == 'rotation' ? 0 : 90,
          ),
          isFalse,
        );
      }
    },
  );
}
