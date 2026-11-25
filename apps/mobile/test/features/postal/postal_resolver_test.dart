import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/postal/postal_resolver.dart';
import 'package:riderbiz_mobile/features/postal/postal_pilot_catalog.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';

const printed =
    'Persona Ejemplo\nCalle Roble 4\nES76079 8212\n'
    'Vittava\nNAvarra\n31610\nLIQUIDO\nCYCLE 1';
const syntheticA = PostalPlace(
  id: 'a',
  countryCode: 'ES',
  postalCode: '01001',
  locality: 'Villa Uno',
  municipality: 'Municipio Uno',
  province: 'Provincia Prueba',
  source: 'test-fixture-only',
);
const syntheticB = PostalPlace(
  id: 'b',
  countryCode: 'ES',
  postalCode: '01001',
  locality: 'Villa Dos',
  municipality: 'Municipio Dos',
  province: 'Provincia Prueba',
  source: 'test-fixture-only',
);

void main() {
  test('31610 yields a traceable partial-catalog proposal, not exhaustive coverage', () {
    final r = PostalResolver.resolve(
      catalog: riderbizPostalPilotCatalog,
      countryCode: 'ES',
      postalCode: '31610',
    );
    expect(r.place!.locality, 'Villava/Atarrabia');
    expect(r.place!.province, 'Navarra');
    expect(r.status, PostalResolutionStatus.proposal);
    expect(r.completeForCode, isFalse);
    expect(r.place!.source, startsWith('https://sedeelectronica.villava.es/'));
  });
  for (final observed in [
    'Villava',
    'Atarrabia',
    'Vittava',
    'VILLAVA / ATARRABIA',
    'NAvarra',
  ]) {
    test(
      'postal proposal tolerates case, bilingual alias or small OCR error: $observed',
      () {
        final r = PostalResolver.resolve(
          catalog: riderbizPostalPilotCatalog,
          countryCode: 'ES',
          postalCode: '31610',
          observedLocality: observed,
        );
        expect(r.inferred, isTrue);
      },
    );
  }
  test('clearly contradictory locality requires review', () {
    final r = PostalResolver.resolve(
      catalog: riderbizPostalPilotCatalog,
      countryCode: 'ES',
      postalCode: '31610',
      observedLocality: 'Madrid',
    );
    expect(r.status, PostalResolutionStatus.conflict);
    expect(r.place, isNull);
  });
  test('unknown postcode does not invent a province from its prefix', () {
    final r = PostalResolver.resolve(
      catalog: riderbizPostalPilotCatalog,
      countryCode: 'ES',
      postalCode: '31001',
    );
    expect(r.status, PostalResolutionStatus.notCovered);
    expect(r.place, isNull);
  });
  test(
    'country is mandatory and the same foreign code is not mapped to Spain',
    () {
      for (final country in [null, '', 'FR', 'PT']) {
        expect(
          PostalResolver.resolve(
            catalog: riderbizPostalPilotCatalog,
            countryCode: country,
            postalCode: '31610',
          ).inferred,
          isFalse,
        );
      }
    },
  );
  test('malformed codes are not repaired by guessing digits', () {
    for (final code in ['3161O', '3161', '316100', '00000', '99001']) {
      expect(
        PostalResolver.resolve(
          catalog: riderbizPostalPilotCatalog,
          countryCode: 'ES',
          postalCode: code,
        ).inferred,
        isFalse,
      );
    }
  });
  test('shared postcode remains ambiguous and preserves leading zero', () {
    final c = PostalCatalog(version: 'test', places: [syntheticA, syntheticB]);
    final r = PostalResolver.resolve(
      catalog: c,
      countryCode: 'ES',
      postalCode: '01001',
    );
    expect(r.status, PostalResolutionStatus.ambiguous);
    expect(r.candidates.length, 2);
    expect(r.candidates.first.postalCode, '01001');
    expect(r.place, isNull);
  });
  test('explicit route scope can select one matching locality, not an unrelated one', () {
    final c = PostalCatalog(version: 'test', places: [syntheticA, syntheticB]);
    final r = PostalResolver.resolve(
      catalog: c,
      countryCode: 'ES',
      postalCode: '01001',
      routePlaceIds: {'b'},
    );
    expect(r.place!.id, 'b');
    expect(r.usedRoute, isTrue);
    expect(
      PostalResolver.resolve(
        catalog: c,
        countryCode: 'ES',
        postalCode: '01001',
        routePlaceIds: {'unrelated'},
      ).status,
      PostalResolutionStatus.conflict,
    );
  });
  test(
    'only exact locality evidence resolves a shared code without route scope',
    () {
      final c = PostalCatalog(
        version: 'test',
        places: [syntheticA, syntheticB],
      );
      expect(
        PostalResolver.resolve(
          catalog: c,
          countryCode: 'ES',
          postalCode: '01001',
          observedLocality: 'Villa Dos',
        ).place!.id,
        'b',
      );
      expect(
        PostalResolver.resolve(
          catalog: c,
          countryCode: 'ES',
          postalCode: '01001',
          observedLocality: 'Villa Dox',
        ).status,
        PostalResolutionStatus.ambiguous,
      );
    },
  );
  test('parser handles the captured pattern and preserves original OCR', () {
    final text = printed;
    final draft = RealLabelProbeParser.parse(
      text,
      postalCatalog: riderbizPostalPilotCatalog,
      countryCode: 'ES',
    );
    expect(draft.fields['CP'], '31610');
    expect(draft.fields['LOCALIDAD'], 'Villava/Atarrabia');
    expect(draft.fields['PROVINCIA'], 'Navarra');
    expect(draft.rawText, text);
    expect(draft.hasAddress, isTrue);
    expect(draft.postalResolution.inferred, isTrue);
  });
  test('LIQUIDO and LIQUIDA never become locality candidates', () {
    for (final marker in ['LIQUID', 'LIQUIDO', 'LIQUIDA']) {
      final d = RealLabelProbeParser.parse(
        'Calle Roble 4\nVilla Ejemplo\n31001\n$marker',
      );
      expect(d.fields['LOCALIDAD'], 'Villa Ejemplo');
    }
  });
  test('multiple postcodes, streets and explicit foreign destination cannot be completed', () {
    final text = printed;
    for (final extra in [
      '\n28001 Otra Ciudad',
      '\nCalle Sauce 9',
      '\nFRANCE',
    ]) {
      final d = RealLabelProbeParser.parse(
        text + extra,
        postalCatalog: riderbizPostalPilotCatalog,
        countryCode: 'ES',
      );
      expect(d.hasAddress, isFalse);
      expect(d.fields.containsKey('PROVINCIA'), isFalse);
    }
  });
  test('two frames still required; postal lookup never adds a second OCR vote or logs data', () async {
    var time = 100;
    final logs = <String>[];
    final s = RealLabelProbeSession<int>(
      recognizeText: (_) async => printed,
      closePort: () async {},
      clearFrame: (_) {},
      rotationOf: (_) => 90,
      onChanged: () {},
      postalCatalog: riderbizPostalPilotCatalog,
      countryCode: 'ES',
      nowMilliseconds: () => time,
      onDiagnostic: logs.add,
    );
    await s.recognize(1);
    expect(s.latest!.confirmed, isFalse);
    time = 400;
    await s.recognize(2);
    expect(s.latest!.confirmed, isTrue);
    expect(logs.join(), contains('REAL_POSTAL'));
    for (final private in ['Roble', '31610', 'Vittava', 'Persona']) {
      expect(logs.join(), isNot(contains(private)));
    }
    s.clear();
    time = 700;
    await s.recognize(3);
    expect(s.latest!.confirmed, isFalse);
    s.dispose();
  });
  test(
    'catalog rejects duplicate locality/code records and malformed entries',
    () {
      expect(
        () => PostalCatalog(version: 'test', places: [syntheticA, syntheticA]),
        throwsArgumentError,
      );
      expect(
        () => PostalCatalog(
          version: 'test',
          places: [
            const PostalPlace(
              id: 'bad',
              countryCode: 'ES',
              postalCode: '100',
              locality: 'A',
              municipality: 'A',
              province: 'B',
              source: 'test',
            ),
          ],
        ),
        throwsArgumentError,
      );
    },
  );
}
