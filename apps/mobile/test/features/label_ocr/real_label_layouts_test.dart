import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';
import 'package:riderbiz_mobile/features/workspace/cartociudad_geocoder.dart';
import 'package:riderbiz_mobile/features/label_ocr/guided_recipient_reader.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_text_observation.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';
import 'package:riderbiz_mobile/features/postal/address_pattern.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';

// Layouts of the real labels in Drive «Etiquetas» (21/11/2026), rebuilt with
// fictitious recipients: only the structure and irregularities are kept.
RealLabelProbeDraft _parse(String text) => RealLabelProbeParser.parse(text, recipientBlock: true,
    postalCatalog: riderbizNavarraPostalCatalog, countryCode: 'ES');

void _routable(RealLabelProbeDraft d) {
  expect(d.hasAddress, isTrue);
  expect(d.fields['CP'], '31610');
  final street = d.fields['DIRECCION']!;
  expect(addressPattern(street).portal, '7');
  expect(streetNeedsReview(street, d.fields['LOCALIDAD'] ?? ''), isFalse);
}

void main() {
  test('Correos Express ePAQ24: «C.» street, big standalone postcode, depot line, locality with province', () {
    _routable(_parse('PERSONA DE PRUEBA\nC. MAYOR 7, 1D\n31610\nPAMPLONA 310\nVILLAVA - NAVARRA'));
    expect(OperatorEvidenceResolver.textBrands('93 - ePAQ24'), {'correos_express'});
    final d = _parse('PERSONA DE PRUEBA\nC. MAYOR 7, 1D\n31610\nPAMPLONA 310\nVILLAVA - NAVARRA');
    // «PAMPLONA 310» is the depot, never the locality.
    expect(d.fields['LOCALIDAD']!.toUpperCase(), isNot(contains('PAMPLONA')));
    expect(d.fields['LOCALIDAD']!.toUpperCase(), contains('VILLAVA'));
  });

  test('Correos Express: «93 - ePAQ24» framed with the recipient identifies the carrier', () {
    expect(carrierLogoLines(['PERSONA DE PRUEBA', 'C. MAYOR 7', '1D', '31610', '93 - ePAQ24']), {'correos_express'});
    expect(carrierLogoLines(['93-EPAO24']), {'correos_express'});
    expect(carrierLogoLines(['C. MAYOR 24']), isEmpty);
  });

  test('two reads of the same address agree despite spacing and an alternating misread (A, B, A)', () {
    final consensus = RealLabelProbeConsensus();
    final a = _parse('PERSONA DE PRUEBA\nC. MAYOR 7, 1D\n31610\nVILLAVA - NAVARRA');
    final a2 = _parse('PERSONA DE PRUEBA\nC. MAYOR 7,1D\n31610\nVILLAVA - NAVARRA');
    final b = _parse('PERSONA DE PRUEBA\nC. MAYDR 7, 1D\n31610\nVILLAVA - NAVARRA');
    expect(consensus.observe(a, nowMilliseconds: 0, rotation: 90), isFalse);
    expect(consensus.observe(b, nowMilliseconds: 500, rotation: 90), isFalse);
    expect(consensus.observe(a2, nowMilliseconds: 1000, rotation: 90), isTrue);
    // Never across more than two seconds.
    expect(consensus.observe(b, nowMilliseconds: 3600, rotation: 90), isFalse);
  });

  test('Correos Express: the sender sticker «PILOT - CORREOS STD» is not a second operator', () {
    for (final text in ['93 - ePAQ24\nPILOT - CORREOS STD\nECOM_CBL', 'PILOT-CORREOS STD\n93 - ePAQ24']) {
      final e = OperatorEvidenceResolver.resolve(text: text, visualBrands: const []);
      expect(e.conflict, isFalse, reason: text);
      expect(e.brand?.id, 'correos_express', reason: text);
    }
    expect(OperatorEvidenceResolver.textBrands('PILOT - CORREOS STD\nECOM_CBL'), isEmpty);
  });

  test('Ecoscooting / Cainiao: postcode and locality first, masked name, «n°7» portal', () {
    _routable(_parse('31610 Villava/Atarrabia\nNavarra Spain\nPersona ******* ******\n********9770\nCalle Mayor, n°7 1D'));
    _routable(_parse('31610\nVillava/Atarrabia\nNavarra Spain\nPersona *******\nCalle Mayor, n°7 1D'));
    expect(OperatorEvidenceResolver.textBrands('ECO SCOOTING\nURBAN DELIVERY HEROES'), {'ecoscooting'});
    expect(OperatorEvidenceResolver.textBrands('CAI NIAO'), {'cainiao'});
  });

  test('Cainiao + Ecoscooting on one label: Ecoscooting delivers, never a conflict', () {
    for (final logo in ['CAI NIAO', 'CAI\nNIΛO', 'CAINI/\\O']) {
      final e = OperatorEvidenceResolver.resolve(
          text: '$logo\nECO SCOOTING\nURBAN DELIVERY HEROES', visualBrands: const []);
      expect(e.conflict, isFalse, reason: logo);
      expect(e.brand?.id, 'ecoscooting', reason: logo);
    }
    // Only last-mile operators: Cainiao alone is read as Ecoscooting.
    expect(OperatorEvidenceResolver.resolve(text: 'CAI NIΛO', visualBrands: const []).brand?.id, 'ecoscooting');
    // Two other networks stay a conflict.
    expect(OperatorEvidenceResolver.resolve(text: 'GLS\nSEUR', visualBrands: const []).conflict, isTrue);
  });

  test('«nº», «n°», «n.º», «Nº», a bare «n» and «núm.» before the portal are the number marker', () {
    for (final street in ['Calle Mayor, nº7 1D', 'Calle Mayor, n°7 1D', 'Calle Mayor, n.º 7, 1D', 'Calle Mayor, Nº 7 1D',
        'Calle Mayor, n7 1D', 'Calle Mayor, N 7 1D', 'Calle Mayor, núm. 7 1D', 'Calle Mayor n7']) {
      final p = addressPattern(street);
      expect(p.portal, '7', reason: street);
      expect(p.name.toUpperCase(), 'CALLE MAYOR', reason: street);
      expect(streetNeedsReview(street, 'Villava'), isFalse, reason: street);
    }
    // Street names starting with N are never cut.
    expect(addressPattern('Calle Navas 7, 1D').name, 'Calle Navas');
    expect(addressPattern('Calle Noain, 3').name, 'Calle Noain');
    expect(addressPattern('Avenida N 2 de Mayo 5').portal, '5');
  });

  test('Ecoscooting: «Navarra Spain» read as the place line is the province, never a conflict', () {
    final d = _parse('31610\nNavarra Spain\nPersona *******\nCalle Mayor, n°7 1D');
    expect(d.ambiguous, isFalse);
    _routable(d);
  });

  test('GLS: recipient without postcode, postcode beside the routing code', () {
    final context = OcrTextObservation(text: 'T40\nMUTILVA BAJA\n31610 1/1', lines: const [
      OcrTextLine('T40', left: 10, top: 10, right: 60, bottom: 40),
      OcrTextLine('MUTILVA BAJA', left: 10, top: 50, right: 160, bottom: 65),
      OcrTextLine('31610 1/1', left: 10, top: 70, right: 160, bottom: 85),
    ]);
    final text = glsRecipientWithPostcode('GLS. 43001340749371\nPersona Prueba\nCalle Mayor, 7, 1d\nVillava\nNAVARRA', context);
    _routable(_parse(text!));
  });

  test('Logisfashion warehouse label: carrier from «OTV_GLS», no postcode or locality to complete', () {
    expect(OperatorEvidenceResolver.textBrands('ORIGEN: LOGISFASHION - Fontanar\nOTV_GLS'), {'gls'});
    final d = _parse('Persona De Prueba\nCalle Mayor, 7, 1d\nNavarra España');
    expect(d.hasAddress, isFalse);
    expect(d.fields['CP'], isNull);
  });

  test('DHL Parcel Connect printed without a street: never routable as is', () {
    final d = _parse('Persona De Prueba\nVillava D 01º-D\n31610 Villava\nSPAIN');
    expect(streetNeedsReview(d.fields['DIRECCION'] ?? '', d.fields['LOCALIDAD'] ?? ''), isTrue);
  });

  test('CTT Express: depot line under the postcode does not replace the address', () {
    _routable(_parse('Persona De Prueba\nCalle Mayor 7, 1d\n31610 VILLAVA\n003102 C.O. PAMPLONA N41\nESPAÑA'));
  });

  test('Amazon: locality and province on one line above a standalone postcode', () {
    _routable(_parse('Persona Prueba\nCalle Mayor, 7, 1d\nVillava NAvarra\n31610'));
  });

  test('the printed locality and province are found after a street without postcode', () {
    expect(placeAfterStreet('Persona\nCalle Mayor, 7, 1d\nVillava\nNAVARRA', 'Calle Mayor, 7, 1d'),
        (locality: 'Villava', province: 'NAVARRA'));
    expect(placeAfterStreet('Persona\nCalle Mayor, 7, 1d\nNavarra España', 'Calle Mayor, 7, 1d'),
        (locality: '', province: 'NAVARRA'));
  });

  test('a single official postcode is deduced; several or none never are', () async {
    String rows(List<String> cps) => '[${cps.map((cp) => '{"address":"CALLE MAYOR 7, Villava","postalCode":"$cp",'
        '"poblacion":"Villava","province":"Navarra","tip_via":"CALLE","lat":42.8,"lng":-1.6,"portalNumber":7}').join(',')}]';
    final sent = <Uri>[];
    cartoCiudadFetch = (uri) async { sent.add(uri); return rows(['31610']); };
    expect(await deducePostcode('Calle Mayor, 7, 1d', province: 'NAVARRA'), (cp: '31610', locality: 'Villava'));
    // Only street and portal are sent.
    expect(sent.single.queryParameters['q'], 'Calle Mayor 7');
    expect(sent.single.queryParameters['provincia_filter'], 'Navarra');
    cartoCiudadFetch = (uri) async => rows(['31610', '31600']);
    expect(await deducePostcode('Calle Mayor, 7, 1d', province: 'NAVARRA'), isNull);
    cartoCiudadFetch = (uri) async => null;
    expect(await deducePostcode('Calle Mayor, 7, 1d', locality: 'Villava'), isNull);
  });

  test('a deduced postcode completes the reading and stays marked', () async {
    var now = 0;
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '', closePort: () async {}, clearFrame: (_) {},
      rotationOf: (_) => 0, onChanged: () {}, nowMilliseconds: () => now,
      postalCatalog: riderbizNavarraPostalCatalog, countryCode: 'ES',
      postcodeHint: (street, locality, province) => (cp: '31610', locality: 'Villava'),
      recognizeTemplateText: (_) async => const TemplateOcrRead('Persona Prueba\nCalle Mayor, 7, 1d\nNavarra España',
          recipientBlock: true, operatorTextOnly: true, operatorText: 'GLS'));
    addTearDown(session.dispose);
    for (var i = 0; i < 3; i++) {
      now += 400;
      await session.recognize(i);
    }
    final s = session.latest!;
    expect(s.draft.fields['CP'], '31610');
    expect(s.draft.fields['CP_DEDUCIDO'], '1');
    expect(s.accepted, isTrue);
  });

  test('a carrier seen once on a label carries over to the frames of the same street that miss it', () async {
    var now = 0;
    var operator = 'GLS';
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '', closePort: () async {}, clearFrame: (_) {},
      rotationOf: (_) => 0, onChanged: () {}, nowMilliseconds: () => now,
      postalCatalog: riderbizNavarraPostalCatalog, countryCode: 'ES',
      recognizeTemplateText: (_) async => TemplateOcrRead('Persona Prueba\nCalle Mayor, 7, 1d\n31610 Villava',
          recipientBlock: true, operatorTextOnly: true, operatorText: operator));
    addTearDown(session.dispose);
    now += 400;
    await session.recognize(1);
    expect(session.latest!.operatorEvidence.brand?.id, 'gls');
    operator = '';
    now += 400;
    await session.recognize(2);
    now += 400;
    await session.recognize(3);
    expect(session.latest!.operatorEvidence.brand?.id, 'gls');
    expect(session.latest!.accepted, isTrue);
    // Too late or another street: nothing is carried.
    now += 5000;
    await session.recognize(4);
    expect(session.latest!.operatorEvidence.isKnown, isFalse);
  });

  test('GLS is also recognised by its BusinessParcel product and its printed domain', () {
    expect(OperatorEvidenceResolver.textBrands('BusinessParcel (24)'), {'gls'});
    expect(OperatorEvidenceResolver.textBrands('www.gls-group.com/ES/es/proteccion-de-datos/'), {'gls'});
    expect(OperatorEvidenceResolver.textBrands('www.ejemplo.com/gls'), isEmpty);
  });

  test('two GLS packages for one address are told apart by their tracking number', () {
    expect(printedPieceKey('GLS. 43001340749371\nPersona Prueba\nCalle Mayor, 7, 1d'), 'T:h${pieceFingerprint('T:GLS:43001340749371')}');
    expect(printedPieceKey('GLS 43001340749999\nPersona Prueba'), 'T:h${pieceFingerprint('T:GLS:43001340749999')}');
    expect(printedPieceKey('Persona Prueba\nCalle Mayor, 7, 1d'), isNull);
  });

  test('a floor read as «10» may be a misread «1D»: never taken as certain', () {
    expect(doubtfulFloor('10'), '1D');
    expect(doubtfulFloor('2 0'), '2D');
    expect(doubtfulFloor('1D'), isNull);
    expect(doubtfulFloor('01º-D'), isNull);
    expect(doubtfulFloor('3'), isNull);
    expect(streetWithFloor('C. ULZAMA 23, 10', '1D'), 'C. ULZAMA 23, 1D');
    expect(addressPattern(streetWithFloor('Calle Mayor 7 10', '1D')).floor, '1D');
  });
}
