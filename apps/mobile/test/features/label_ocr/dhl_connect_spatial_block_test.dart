import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/dhl_connect_spatial_block.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_text_observation.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';

// Same structure as the observed transcript, with fictional personal values.
OcrTextObservation sample({
  double glyphLeft = 35,
  double glyphRight = 60,
  String glyph = 'L',
  String country = 'SPAIN',
  String header = 'DHL PARCEL CONNECT -ZHL',
  bool focused = false,
  bool beforeStreet = false,
}) {
  final text = [
    if (!focused) ...[
      header,
      'Calle Origen 2, Sevenum, NL-5975 WG',
      'Empresa Remitente BV',
      'CMR',
      'V60',
    ],
    'Persona de Prueba',
    if (beforeStreet) glyph,
    'Villava D 01°-D',
    if (!beforeStreet) glyph,
    '31610 Villava',
    country,
    if (!focused) ...[
      'Timé',
      'Day',
      '07 ka',
      'Weigh',
      '2026-09-07 Piece',
      'Crested',
      'EU0000000',
      'Relerence',
      '(2L)ES31610+70000000',
      '(J)VGL00000000000000000000',
    ],
  ];
  final nameIndex = text.indexOf('Persona de Prueba');
  return OcrTextObservation(
    text: text.join('\n'),
    lines: [
      for (var i = 0; i < text.length; i++)
        OcrTextLine(
          text[i],
          left: text[i] == glyph ? glyphLeft : 100,
          right: text[i] == glyph ? glyphRight : 400,
          top: ((i - nameIndex) * 30 + 200).toDouble(),
          bottom: ((i - nameIndex) * 30 + 220).toDouble(),
        ),
    ],
  );
}

RealLabelProbeDraft parse(String text) => RealLabelProbeParser.parse(
  text,
  postalCatalog: riderbizNavarraPostalCatalog,
  countryCode: 'ES',
);

void main() {
  test(
    'observed trailing corner plus accented metadata extracts current data',
    () {
      final observation = sample();
      expect(parse(observation.text).hasAddress, isFalse);
      final clean = DhlConnectSpatialBlock.clean(observation),
          draft = parse(clean);
      expect(draft.fields['DESTINATARIO_CANDIDATO'], 'Persona de Prueba');
      expect(draft.fields['DIRECCION'], 'Villava D 01°-D');
      expect(draft.fields['CP'], '31610');
      expect(draft.fields['LOCALIDAD'], 'Villava / Atarrabia');
      expect(draft.hasAddress, isTrue);
      expect(observation.text, contains('\nL\n'));
    },
  );
  test(
    'a right-side corner and a corner before the street are also filtered',
    () {
      for (final observation in [
        sample(glyphLeft: 460, glyphRight: 480),
        sample(beforeStreet: true),
      ]) {
        expect(
          parse(DhlConnectSpatialBlock.clean(observation)).hasAddress,
          isTrue,
        );
      }
    },
  );
  test(
    'an aligned door letter remains untouched and cannot falsely complete',
    () {
      for (final left in [95.0, 100.0, 120.0, 300.0]) {
        final observation = sample(glyphLeft: left, glyphRight: left + 12);
        expect(DhlConnectSpatialBlock.clean(observation), observation.text);
        expect(parse(observation.text).hasAddress, isFalse);
      }
    },
  );
  test('unknown text or a door number outside the column is never erased', () {
    for (final glyph in ['1', 'A', 'Extra: datos', '??']) {
      final observation = sample(glyph: glyph);
      expect(DhlConnectSpatialBlock.clean(observation), observation.text);
    }
  });
  test(
    'foreign destinations and other carriers do not use the Spanish template',
    () {
      for (final observation in [
        sample(country: 'FRANCE'),
        sample(header: 'CTT EXPRESS'),
      ]) {
        expect(DhlConnectSpatialBlock.clean(observation), observation.text);
      }
    },
  );
  test('two postal country anchors are not spatially disambiguated', () {
    final a = sample();
    final observation = OcrTextObservation(
      text: '${a.text}\n28001 Madrid\nSPAIN',
      lines: [
        ...a.lines,
        const OcrTextLine(
          '28001 Madrid',
          left: 100,
          right: 400,
          top: 900,
          bottom: 920,
        ),
        const OcrTextLine(
          'SPAIN',
          left: 100,
          right: 200,
          top: 930,
          bottom: 950,
        ),
      ],
    );
    expect(DhlConnectSpatialBlock.clean(observation), observation.text);
  });
  test(
    'missing mismatched or invalid native boxes keep the original transcript',
    () {
      final a = sample();
      for (final lines in [
        <OcrTextLine>[],
        a.lines.reversed.toList(),
        [
          const OcrTextLine(
            'DHL PARCEL CONNECT -ZHL',
            left: double.nan,
            right: 400,
            top: 10,
            bottom: 20,
          ),
          ...a.lines.skip(1),
        ],
      ]) {
        final observation = OcrTextObservation(text: a.text, lines: lines);
        expect(DhlConnectSpatialBlock.clean(observation), a.text);
      }
    },
  );
  test('authorized crop may omit header while an unclassified crop cannot', () {
    final observation = sample(focused: true);
    expect(DhlConnectSpatialBlock.clean(observation), observation.text);
    final draft = RealLabelProbeParser.parse(
      DhlConnectSpatialBlock.clean(observation, recipientBlock: true),
      recipientBlock: true,
    );
    expect(draft.fields['DESTINATARIO_CANDIDATO'], 'Persona de Prueba');
    expect(draft.fields['DIRECCION'], 'Villava D 01°-D');
    expect(draft.hasAddress, isTrue);
  });
  test(
    'two fresh filtered reads confirm while preserving each original text',
    () async {
      var ms = 0;
      final raw = [sample(), sample(beforeStreet: true)];
      final session = RealLabelProbeSession<int>(
        recognizeText: (_) async => '',
        recognizeTemplateText: (i) async => TemplateOcrRead(
          raw[i].text,
          parsingText: DhlConnectSpatialBlock.clean(raw[i]),
        ),
        closePort: () async {},
        clearFrame: (_) {},
        rotationOf: (_) => 90,
        onChanged: () {},
        nowMilliseconds: () => ms,
        postalCatalog: riderbizNavarraPostalCatalog,
        countryCode: 'ES',
      );
      await session.recognize(0);
      expect(session.latest!.accepted, isFalse);
      ms = 900;
      await session.recognize(1);
      // This real label was printed without its street: confirmed, but held
      // for the rider to correct before it can be saved or routed.
      expect(session.latest!.confirmed, isTrue);
      expect(session.latest!.invalidStreet, isTrue);
      expect(session.latest!.accepted, isFalse);
      expect(
        session.latest!.draft.fields['DESTINATARIO_CANDIDATO'],
        'Persona de Prueba',
      );
      expect(session.latest!.draft.rawText, raw[1].text);
      session.dispose();
    },
  );
  test('a recipient name read differently never delays the same address (RB-OCR-039)', () {
    final raw = DhlConnectSpatialBlock.clean(sample());
    final a = parse(raw),
        b = parse(raw.replaceFirst('Persona de Prueba', 'Otra Persona'));
    final consensus = RealLabelProbeConsensus();
    expect(consensus.observe(a, nowMilliseconds: 0, rotation: 90), isFalse);
    expect(consensus.observe(b, nowMilliseconds: 700, rotation: 90), isTrue);
  });
  test(
    'accented metadata is not needed when no corner interrupts the address',
    () {
      final raw = sample().text.replaceFirst('\nL\n', '\n');
      expect(parse(raw).hasAddress, isTrue);
    },
  );
}
