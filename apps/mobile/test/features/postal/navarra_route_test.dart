import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/postal/postal_resolver.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';
import 'package:riderbiz_mobile/features/postal/postal_route_context.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';

const a = PostalPlace(
  id: 'a',
  countryCode: 'ES',
  postalCode: '01001',
  locality: 'Villa Uno',
  municipality: 'Municipio Uno',
  province: 'Provincia de prueba',
  source: 'test only',
  streetNames: ['CALLE ROBLE'],
);
const b = PostalPlace(
  id: 'b',
  countryCode: 'ES',
  postalCode: '01001',
  locality: 'Villa Dos',
  municipality: 'Municipio Dos',
  province: 'Provincia de prueba',
  source: 'test only',
  streetNames: ['CALLE SAUCE'],
);
PostalCatalog sample() => PostalCatalog(version: 'test', places: [a, b]);

void main() {
  test(
    'Navarra compilation matches source manifest and stays non-exhaustive',
    () {
      final c = riderbizNavarraPostalCatalog;
      expect(c.places.length, 979);
      expect(c.places.map((p) => p.postalCode).toSet().length, 264);
      expect(c.completePostalKeys, isEmpty);
      expect(navarraPostalMetadata['sourceFeatures'], 181185);
      expect(
        c.places.every((p) => p.countryCode == 'ES' && p.province == 'Navarra'),
        isTrue,
      );
      expect(navarraPostalMetadata['attribution'], contains('CC BY 4.0'));
    },
  );
  test('Drive relations are preserved and disputed postal assignments block correction', () {
    final c = riderbizNavarraPostalCatalog;
    expect(c.lookup('ES', '31600').length, 3);
    final disputed = c.places.where((p) => p.requiresAddressReview).toList();
    expect(disputed.length, 4);
    expect(
      c.lookup('ES', '31600').where((p) => p.requiresAddressReview).length,
      2,
    );
    expect(
      PostalResolver.resolve(
        catalog: c,
        countryCode: 'ES',
        postalCode: '31600',
      ).status,
      PostalResolutionStatus.ambiguous,
    );
    final clean = PostalResolver.resolve(
      catalog: c,
      countryCode: 'ES',
      postalCode: '31600',
      observedLocality: 'Burlada',
    );
    expect(clean.place!.locality, 'Burlada / Burlata');
    expect(clean.reviewCandidateCount, 2);
    expect(clean.sourceCandidates.length, 3);
    final bad = PostalResolver.resolve(
      catalog: c,
      countryCode: 'ES',
      postalCode: '31620',
      observedLocality: 'Burlada',
    );
    expect(bad.place, isNull);
    expect(bad.blocksAddress, isTrue);
  });
  test('31610 proposes Villava from the exact Drive association', () {
    final r = PostalResolver.resolve(
      catalog: riderbizNavarraPostalCatalog,
      countryCode: 'ES',
      postalCode: '31610',
      observedLocality: 'Vittava',
    );
    expect(r.place!.locality, 'Villava / Atarrabia');
    expect(r.place!.municipality, 'Villava / Atarrabia');
    expect(r.place!.province, 'Navarra');
    expect(r.completeForCode, isFalse);
  });
  test('31192 remains shared until supported by route or matching text', () {
    final c = riderbizNavarraPostalCatalog;
    final r = PostalResolver.resolve(
      catalog: c,
      countryCode: 'ES',
      postalCode: '31192',
    );
    expect(r.status, PostalResolutionStatus.ambiguous);
    final ids = c
        .lookup('ES', '31192')
        .where((p) => p.locality == 'Mutilva / Mutiloa')
        .map((p) => p.id)
        .toSet();
    final selected = PostalResolver.resolve(
      catalog: c,
      countryCode: 'ES',
      postalCode: '31192',
      routePlaceIds: ids,
    );
    expect(selected.place!.locality, 'Mutilva / Mutiloa');
    expect(selected.usedRoute, isTrue);
    expect(selected.excludedByRouteCount, 9);
    expect(selected.sourceCandidates.length, 10);
  });
  test('GDP street names can corroborate the Villava label', () {
    final c = riderbizNavarraPostalCatalog;
    expect(
      c.lookup('ES', '31610').single.streetNames.map(normalizePostalStreet),
      contains('CALLE ULZAMA'),
    );
    final r = PostalResolver.resolve(
      catalog: c,
      countryCode: 'ES',
      postalCode: '31610',
      observedStreet: 'Calle Ulzama, 23, 1d',
    );
    expect(r.usedStreet, isTrue);
    expect(r.place!.id, 'es-gdp-entidad-894');
  });
  test('context serialization validates schema, country and known IDs', () {
    final c = sample();
    final original = PostalRouteContext(
      countryCode: 'ES',
      placeIds: {'b', 'a'},
    );
    final restored = PostalRouteContext.fromJson(original.toJson(), c);
    expect(restored.placeIds, {'a', 'b'});
    expect(() => restored.placeIds.add('x'), throwsUnsupportedError);
    for (final input in [
      'invalid',
      '[]',
      '{"schema":1,"countryCode":"FR","placeIds":[]}',
      '{"schema":1,"countryCode":"ES","placeIds":["unknown"]}',
      '{"schema":1,"countryCode":"ES","placeIds":[],"extra":true}',
    ]) {
      expect(
        () => PostalRouteContext.fromJson(input, c),
        throwsFormatException,
      );
    }
  });
  test(
    'street evidence resolves an otherwise shared code without fuzzy matching',
    () {
      final c = sample();
      final r = PostalResolver.resolve(
        catalog: c,
        countryCode: 'ES',
        postalCode: '01001',
        observedStreet: 'Calle Roble, 4, 2 B',
      );
      expect(r.place!.id, 'a');
      expect(r.usedStreet, isTrue);
      expect(
        PostalResolver.resolve(
          catalog: c,
          countryCode: 'ES',
          postalCode: '01001',
          observedStreet: 'Calle R0ble 4',
        ).status,
        PostalResolutionStatus.ambiguous,
      );
    },
  );
  test('route cannot conceal exact locality or street contradicting it', () {
    final c = sample();
    expect(
      PostalResolver.resolve(
        catalog: c,
        countryCode: 'ES',
        postalCode: '01001',
        observedLocality: 'Villa Dos',
        routePlaceIds: {'a'},
      ).status,
      PostalResolutionStatus.conflict,
    );
    expect(
      PostalResolver.resolve(
        catalog: c,
        countryCode: 'ES',
        postalCode: '01001',
        observedStreet: 'CALLE SAUCE 9',
        routePlaceIds: {'a'},
      ).status,
      PostalResolutionStatus.conflict,
    );
    expect(
      PostalResolver.resolve(
        catalog: c,
        countryCode: 'ES',
        postalCode: '01001',
        observedLocality: 'Villa Dos',
        observedStreet: 'CALLE ROBLE 9',
      ).status,
      PostalResolutionStatus.conflict,
    );
  });
  test('same street in both localities is insufficient to select one', () {
    final c = PostalCatalog(
      version: 'test',
      places: [
        a,
        const PostalPlace(
          id: 'b',
          countryCode: 'ES',
          postalCode: '01001',
          locality: 'Villa Dos',
          municipality: 'M2',
          province: 'P',
          source: 'test',
          streetNames: ['CALLE ROBLE'],
        ),
      ],
    );
    expect(
      PostalResolver.resolve(
        catalog: c,
        countryCode: 'ES',
        postalCode: '01001',
        observedStreet: 'Calle Roble 4',
      ).status,
      PostalResolutionStatus.ambiguous,
    );
  });
  test('bilingual street descriptor exposes exact Spanish alias', () {
    expect(
      postalStreetAliases(
        'CALLE / KALEA CONCEJO DE SARRIGUREN / SARRIGUREN KONTZEJUAREN',
      ),
      contains('CALLE CONCEJO DE SARRIGUREN'),
    );
    expect(normalizePostalStreet('C/ Roble, 4, 2 B'), 'CALLE ROBLE');
    expect(normalizePostalStreet('Calle 8 de Marzo 7'), 'CALLE 8 DE MARZO');
  });
  test('parser never adds a neighbourhood solely from postcode', () {
    final d = RealLabelProbeParser.parse(
      'Calle Ejemplo 4\n31001 Pamplona',
      countryCode: 'ES',
      postalCatalog: riderbizNavarraPostalCatalog,
    );
    expect(d.fields.containsKey('BARRIO'), isFalse);
  });
  test(
    'changing route invalidates pending reads and old confirmation votes',
    () async {
      final pending = Completer<String>();
      var calls = 0;
      final c = sample();
      final session = RealLabelProbeSession<int>(
        recognizeText: (_) async {
          calls++;
          return calls == 1 ? pending.future : 'Calle Roble 4\n01001 Villa Uno';
        },
        closePort: () async {},
        clearFrame: (_) {},
        rotationOf: (_) => 90,
        onChanged: () {},
        postalCatalog: c,
        countryCode: 'ES',
        routePlaceIds: {'a'},
      );
      final work = session.recognize(1);
      session.updatePostalRoute(
        PostalRouteContext(countryCode: 'ES', placeIds: {'b'}),
      );
      pending.complete('Calle Roble 4\n01001 Villa Uno');
      await work;
      expect(session.latest, isNull);
      await session.recognize(2);
      expect(session.latest!.confirmed, isFalse);
      expect(
        session.latest!.draft.postalResolution.status,
        PostalResolutionStatus.conflict,
      );
      session.updatePostalRoute(
        PostalRouteContext(countryCode: 'ES', placeIds: {'a'}),
      );
      await session.recognize(3);
      expect(session.latest!.confirmed, isFalse);
      session.dispose();
    },
  );
  test('invalid context preserves the previously configured route', () {
    final s = RealLabelProbeSession<int>(
      recognizeText: (_) async => '',
      closePort: () async {},
      clearFrame: (_) {},
      rotationOf: (_) => 0,
      onChanged: () {},
      postalCatalog: sample(),
      countryCode: 'ES',
      routePlaceIds: {'a'},
    );
    expect(
      () => s.updatePostalRoute(
        PostalRouteContext(countryCode: 'ES', placeIds: {'unknown'}),
      ),
      throwsFormatException,
    );
    expect(s.routePlaceIds, {'a'});
    s.dispose();
  });
}
