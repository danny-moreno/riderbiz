import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';
import 'package:riderbiz_mobile/features/label_ocr/dhl_connect_text_block.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';

String label({
  String header = 'CMR DHL PARCEL CONNECT-2L',
  String name = 'Persona de Prueba',
  String street = 'Villava D 01°-D',
  String country = 'SPAIN',
  String sender = 'Remitente Ejemplo\nCalle Origen 2, NL-5975 WG',
  String suffix = 'Time\niay\nD7kg\nWeigh\nPiece\n|2026-09-07\nCrenied\nEU0000000\nRelerence\n(2L)ES31610+70000000\n(J)VGL00000000000000000000',
}) => '$header\n$sender\n$name\n$street\n31610 Villava\n$country\n$suffix';
RealLabelProbeDraft parse(String text) => RealLabelProbeParser.parse(
  text,
  postalCatalog: riderbizNavarraPostalCatalog,
  countryCode: 'ES',
);
void main() {
  test('observed DHL structure assigns an unprefixed recipient address', () {
    final raw = label(), d = parse(raw);
    expect(d.fields['DESTINATARIO_CANDIDATO'], 'Persona de Prueba');
    expect(d.fields['DIRECCION'], 'Villava D 01°-D');
    expect(d.fields['CP'], '31610');
    expect(d.fields['LOCALIDAD'], 'Villava / Atarrabia');
    expect(d.fields['PAIS'], 'España');
    expect(d.hasAddress, isTrue);
    expect(d.textLayoutName, DhlConnectTextBlock.name);
    expect(d.rawText, raw);
  });
  test(
    'different personal values are read instead of copied from the sample',
    () {
      final d = parse(
        label(name: 'Ana Pérez García', street: 'Paseo Nuevo 47'),
      );
      expect(d.fields['DESTINATARIO_CANDIDATO'], 'Ana Pérez García');
      expect(d.fields['DIRECCION'], 'Paseo Nuevo 47');
    },
  );
  test('a domestic sender postcode is not the recipient postcode', () {
    final d = parse(
      label(sender: 'Empresa Remitente\nCalle Origen 12\n28001 Madrid\nSPAIN'),
    );
    expect(d.hasAddress, isTrue);
    expect(d.fields['CP'], '31610');
    expect(d.fields['DIRECCION'], 'Villava D 01°-D');
  });
  test(
    'a foreign sender country is excluded from recipient postal validation',
    () {
      final d = parse(
        label(sender: 'Empresa Remitente\nTest Street 12\nGERMANY'),
      );
      expect(d.hasAddress, isTrue);
      expect(d.fields['PAIS'], 'España');
    },
  );
  test(
    'routing-code digits below the country cannot create another address',
    () {
      final d = parse(
        label(
          suffix: 'Time\nReferencia\n31610\n28001\n(2L) ES 31610 + 70000000',
        ),
      );
      expect(d.hasAddress, isTrue);
      expect(d.fields['CP'], '31610');
    },
  );
  test('wrapped heading identifies the same text template', () {
    final d = parse(label(header: 'CMR DHL\nPARCEL CONNECT-2L'));
    expect(d.hasAddress, isTrue);
    expect(d.textLayoutName, DhlConnectTextBlock.name);
  });
  test(
    'another operator and an absent heading do not authorize the template',
    () {
      for (final header in [
        'CMR CTT EXPRESS',
        'CMR DHL',
        'Documento comercial',
      ]) {
        final d = parse(
          label(
            header: header,
            sender: 'Empresa Remitente\nOrigen sin prefijo 12',
          ),
        );
        expect(d.textLayoutName, isNull);
        expect(d.fields['DIRECCION'], isNull);
      }
    },
  );
  test('two DHL labels remain ambiguous', () {
    final d = parse(
      '${label()}\n${label(name: 'Otra Persona', street: 'Otra Via 12')}',
    );
    expect(d.textLayoutName, isNull);
    expect(d.ambiguous, isTrue);
    expect(d.hasAddress, isFalse);
  });
  test('missing or foreign destination country cannot activate a Spanish text template', () {
    for (final country in ['', 'NETHERLANDS', 'FRANCE']) {
      final d = parse(label(country: country));
      expect(d.textLayoutName, isNull);
      expect(d.hasAddress, isFalse);
    }
  });
  test(
    'a sender country followed by a foreign destination is not selected',
    () {
      final d = parse(
        label(
          sender: 'Empresa Remitente\nCalle Origen 12\n28001 Madrid\nSPAIN',
          country: 'NETHERLANDS',
        ),
      );
      expect(d.textLayoutName, isNull);
      expect(d.hasAddress, isFalse);
    },
  );
  test('tracking references and numberless lines cannot become a street', () {
    for (final street in [
      'Reference 12345',
      'TRACKING 1234',
      'Villava sin número',
      'JVGL00000000000000',
    ]) {
      final d = parse(
        label(
          street: street,
          sender: 'Empresa Remitente\nOrigen sin prefijo 12',
        ),
      );
      expect(d.textLayoutName, isNull);
      expect(d.fields['DIRECCION'], isNull);
    }
  });
  test('two fresh general OCR calls confirm the text-template address without a logo', () async {
    var ms = 0;
    final raw = label();
    final s = RealLabelProbeSession<int>(
      recognizeText: (_) async => raw,
      closePort: () async {},
      clearFrame: (_) {},
      rotationOf: (_) => 90,
      onChanged: () {},
      nowMilliseconds: () => ms,
      postalCatalog: riderbizNavarraPostalCatalog,
      countryCode: 'ES',
    );
    await s.recognize(1);
    expect(s.latest!.accepted, isFalse);
    ms = 500;
    await s.recognize(2);
    // This real label was printed without its street: confirmed, but held
    // for the rider to correct before it can be saved or routed.
    expect(s.latest!.confirmed, isTrue);
    expect(s.latest!.invalidStreet, isTrue);
    expect(s.latest!.accepted, isFalse);
    expect(s.latest!.layoutModelName, DhlConnectTextBlock.name);
    expect(s.latest!.operatorEvidence.source, OperatorEvidenceSource.text);
    expect(s.latest!.draft.rawText, raw);
    s.dispose();
  });
  test('observed attached routing fragment is accepted without accepting other service words', () {
    for (final suffix in [
      'CONNECTL.',
      'CONNECT2L',
      'CONNECTI.',
      'CONNECT-2L',
    ]) {
      final d = parse(
        label(
          header: 'DHL PARCEL $suffix\nCMR',
          suffix: '07kg\nWeigh\nCreaied\nDelprence\n2026-09-07 Piece',
        ),
      );
      expect(d.fields['DESTINATARIO_CANDIDATO'], 'Persona de Prueba');
      expect(d.fields['DIRECCION'], 'Villava D 01°-D');
      expect(d.hasAddress, isTrue);
    }
    for (final service in ['CONNECTION', 'CONNECTED', 'CONNECTOR']) {
      expect(
        parse(label(header: 'DHL PARCEL $service')).textLayoutName,
        isNull,
      );
    }
  });
  test('one isolated corner glyph between name and address is ignored only in structured extraction', () {
    final raw = label().replaceFirst(
      'Persona de Prueba\n',
      'Persona de Prueba\nL\n',
    );
    final d = parse(raw);
    expect(d.fields['DESTINATARIO_CANDIDATO'], 'Persona de Prueba');
    expect(d.fields['DIRECCION'], 'Villava D 01°-D');
    expect(d.rawText, raw);
  });
  test(
    'at most two corner glyph rows may interrupt the name before the street',
    () {
      final raw = label().replaceFirst(
        'Persona de Prueba\n',
        'Persona de Prueba\nL\n|\n',
      );
      expect(parse(raw).hasAddress, isTrue);
      expect(
        parse(
          raw.replaceFirst(
            'Persona de Prueba\nL\n',
            'Persona de Prueba\nL\nL\n',
          ),
        ).textLayoutName,
        isNull,
      );
      final possibleUnit = label().replaceFirst(
        '31610 Villava',
        'L\n31610 Villava',
      );
      expect(parse(possibleUnit).textLayoutName, isNull);
    },
  );
  test('unknown text and standalone digits between name and street are not discarded', () {
    expect(parse(label(name: 'XYZ')).fields['DESTINATARIO_CANDIDATO'], 'XYZ');
    for (final token in ['??XYZ??', '1', 'Extra: Información']) {
      final raw = label().replaceFirst(
        'Persona de Prueba\n',
        'Persona de Prueba\n$token\n',
      );
      expect(parse(raw).textLayoutName, isNull);
    }
  });
  test('country followed by weight date or routing reference closes the address block', () {
    for (final tail in [
      '07kg\nWeigh\nCreaied',
      '0.7 kg\nReferencia',
      '2026-09-07 Piece',
      'EU1234567',
      '(2L)ES31610+70000000',
    ]) {
      expect(parse(label(suffix: tail)).hasAddress, isTrue);
    }
  });
  test('a domestic sender followed by another recipient is not accepted as delivery', () {
    final raw = label(
      sender: 'Empresa Remitente\nCalle Origen 12\n28001 Madrid\nSPAIN',
      country: 'ITALY',
    );
    expect(parse(raw).textLayoutName, isNull);
    expect(parse(raw).hasAddress, isFalse);
  });
  test(
    'two complete recipient candidates under one heading remain ambiguous',
    () {
      final raw = label(
        suffix: 'Time\nOtra Persona\nOtra Via 12\n28001 Madrid\nSPAIN\nWeigh',
      );
      expect(parse(raw).textLayoutName, isNull);
      expect(parse(raw).hasAddress, isFalse);
    },
  );
  test('observed noisy structure is accepted only after fresh repeated OCR observations', () async {
    final raw = label(
      header: 'DHL PARCEL CONNECTL.\nCMR',
      suffix: '07kg\nWeigh\nCreaied\nDelprence\n2026-09-07 Piece',
    ).replaceFirst('Persona de Prueba\n', 'Persona de Prueba\nL\n');
    var ms = 0;
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => raw,
      closePort: () async {},
      clearFrame: (_) {},
      rotationOf: (_) => 90,
      onChanged: () {},
      nowMilliseconds: () => ms,
      postalCatalog: riderbizNavarraPostalCatalog,
      countryCode: 'ES',
    );
    await session.recognize(1);
    expect(session.latest!.accepted, isFalse);
    ms = 500;
    await session.recognize(2);
    // This real label was printed without its street: confirmed, but held
    // for the rider to correct before it can be saved or routed.
    expect(session.latest!.confirmed, isTrue);
    expect(session.latest!.invalidStreet, isTrue);
    expect(session.latest!.accepted, isFalse);
    expect(
      session.latest!.draft.fields['DESTINATARIO_CANDIDATO'],
      'Persona de Prueba',
    );
    expect(session.latest!.draft.rawText, raw);
    session.dispose();
  });
  test('the focused recipient block also tolerates a corner glyph before the street', () {
    final raw = 'Persona de Prueba\nL\nVillava D 01°-D\n31610 Villava\nSPAIN';
    final d = RealLabelProbeParser.parse(raw, recipientBlock: true);
    expect(d.fields['DESTINATARIO_CANDIDATO'], 'Persona de Prueba');
    expect(d.fields['DIRECCION'], 'Villava D 01°-D');
    expect(d.rawText, raw);
  });
}
