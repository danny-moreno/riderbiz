import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/postal_configuration_database.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/postal/postal_configuration_store.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';
import 'package:riderbiz_mobile/features/postal/postal_resolver.dart';
import 'package:riderbiz_mobile/features/postal/postal_route_context.dart';

// Same OCR error as the physical screenshot. Person and house number are
// synthetic; a matching street never certifies the printed house number.
const mergedLabel =
    'Persona Prueba\nCalle Ulzama, 999, 1d\nVitlava NAvárra\n31610\nLIQUIDO';
const villavaIds = {'es-gdp-entidad-894'};

PostalResolution resolve(String observed) => PostalResolver.resolve(
  catalog: riderbizNavarraPostalCatalog,
  countryCode: 'ES',
  postalCode: '31610',
  observedLocality: observed,
  observedStreet: 'Calle Ulzama, 999, 1d',
  routePlaceIds: villavaIds,
);

PostalCatalog shared() => PostalCatalog(
  version: 'synthetic-only',
  places: const [
    PostalPlace(
      id: 'a',
      countryCode: 'ES',
      postalCode: '01001',
      locality: 'Villa Uno',
      municipality: 'Municipio Uno',
      province: 'Provincia Prueba',
      source: 'synthetic-only',
      streetNames: ['CALLE ROBLE'],
    ),
    PostalPlace(
      id: 'b',
      countryCode: 'ES',
      postalCode: '01001',
      locality: 'Villa Dos',
      municipality: 'Municipio Dos',
      province: 'Provincia Prueba',
      source: 'synthetic-only',
      streetNames: ['CALLE SAUCE'],
    ),
  ],
);

void main() {
  test('screenshot error yields a postal proposal and preserves raw OCR', () {
    final d = RealLabelProbeParser.parse(
      mergedLabel,
      countryCode: 'ES',
      postalCatalog: riderbizNavarraPostalCatalog,
      routePlaceIds: villavaIds,
    );
    expect(d.rawText, mergedLabel);
    expect(d.fields['CP'], '31610');
    expect(d.fields['LOCALIDAD'], 'Villava / Atarrabia');
    expect(d.fields['MUNICIPIO'], 'Villava / Atarrabia');
    expect(d.fields['PROVINCIA'], 'Navarra');
    expect(d.postalResolution.usedRoute, isTrue);
    expect(d.postalResolution.usedStreet, isTrue);
    expect(d.hasAddress, isTrue);
    expect(d.ambiguous, isFalse);
  });

  for (final observed in [
    'Vitlava NAvárra',
    'Vittava Navarra',
    'Villava (Navarra)',
    'Atarrabia Nafarroa',
    'Villava / Atarrabia Navarra',
    'Villava Comunidad Foral de Navarra',
  ]) {
    test(
      'known trailing province is separated before locality comparison: $observed',
      () {
        final r = resolve(observed);
        expect(r.status, PostalResolutionStatus.proposal);
        expect(r.place!.locality, 'Villava / Atarrabia');
        expect(r.place!.province, 'Navarra');
      },
    );
  }

  for (final observed in [
    'Burlada Navarra',
    'Huarte Navarra',
    'Vitlava Madrid',
    'Vitlava Nabarra',
    'Navarra Vitlava',
    'VitlavaNavarra',
    'Vitlava Navarra EXTRA',
    'Vitlava Navarra Navarra',
  ]) {
    test('contradictory or unsupported text remains blocked: $observed', () {
      expect(resolve(observed).status, PostalResolutionStatus.conflict);
      expect(resolve(observed).place, isNull);
    });
  }

  test('full official locality name containing province takes precedence', () {
    final c = PostalCatalog(
      version: 'synthetic-only',
      places: const [
        PostalPlace(
          id: 'x',
          countryCode: 'ES',
          postalCode: '01001',
          locality: 'Villa Navarra',
          municipality: 'Municipio',
          province: 'Navarra',
          source: 'synthetic-only',
        ),
      ],
    );
    final r = PostalResolver.resolve(
      catalog: c,
      countryCode: 'ES',
      postalCode: '01001',
      observedLocality: 'Villa Navarra',
    );
    expect(r.place!.locality, 'Villa Navarra');
  });

  test(
    'shared code is resolved by exact locality after a known province suffix',
    () {
      final r = PostalResolver.resolve(
        catalog: shared(),
        countryCode: 'ES',
        postalCode: '01001',
        observedLocality: 'Villa Dos Provincia Prueba',
      );
      expect(r.place!.id, 'b');
      expect(r.candidates, hasLength(1));
    },
  );

  test('shared code is not resolved by fuzzy locality or province alone', () {
    for (final observed in ['Vilta Uno Provincia Prueba', 'Provincia Prueba']) {
      final r = PostalResolver.resolve(
        catalog: shared(),
        countryCode: 'ES',
        postalCode: '01001',
        observedLocality: observed,
      );
      expect(r.status, PostalResolutionStatus.ambiguous);
      expect(r.candidates, hasLength(2));
    }
  });

  test(
    'route cannot hide an exact different locality with a province suffix',
    () {
      final r = PostalResolver.resolve(
        catalog: shared(),
        countryCode: 'ES',
        postalCode: '01001',
        observedLocality: 'Villa Dos Provincia Prueba',
        routePlaceIds: {'a'},
      );
      expect(r.status, PostalResolutionStatus.conflict);
      expect(r.place, isNull);
    },
  );

  test(
    'street cannot override an exact different locality with province suffix',
    () {
      final r = PostalResolver.resolve(
        catalog: shared(),
        countryCode: 'ES',
        postalCode: '01001',
        observedLocality: 'Villa Dos Provincia Prueba',
        observedStreet: 'Calle Roble 4',
      );
      expect(r.status, PostalResolutionStatus.conflict);
      expect(r.place, isNull);
    },
  );

  test('two fresh recognition calls still required after postal proposal', () {
    final draft = RealLabelProbeParser.parse(
      mergedLabel,
      countryCode: 'ES',
      postalCatalog: riderbizNavarraPostalCatalog,
      routePlaceIds: villavaIds,
    );
    final consensus = RealLabelProbeConsensus();
    expect(
      consensus.observe(draft, nowMilliseconds: 100, rotation: 90),
      isFalse,
    );
    expect(consensus.confirmed, isFalse);
    expect(
      consensus.observe(draft, nowMilliseconds: 300, rotation: 90),
      isTrue,
    );
  });

  test(
    'stored reference and saved scope accept merged province after reopen',
    () async {
      final db = PostalConfigurationDatabase.forTesting(
        NativeDatabase.memory(),
      );
      try {
        final s = PostalConfigurationStore(
          database: db,
          reference: riderbizNavarraPostalCatalog,
          metadata: navarraPostalMetadata,
        );
        await s.loadOrCreate(
          initial: PostalRouteContext(countryCode: 'ES', placeIds: villavaIds),
        );
        final reopened = PostalConfigurationStore(
          database: db,
          reference: riderbizNavarraPostalCatalog,
          metadata: navarraPostalMetadata,
        );
        final catalog = await reopened.prepare();
        final context = await reopened.loadOrCreate();
        final d = RealLabelProbeParser.parse(
          mergedLabel,
          countryCode: context.countryCode,
          routePlaceIds: context.placeIds,
          postalCatalog: catalog,
        );
        expect(d.fields['LOCALIDAD'], 'Villava / Atarrabia');
        expect(d.fields['PROVINCIA'], 'Navarra');
        expect(d.hasAddress, isTrue);
        expect(await db.select(db.postalLocalityRows).get(), hasLength(979));
      } finally {
        await db.close();
      }
    },
  );
}
