import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/postal_configuration_database.dart';
import 'package:riderbiz_mobile/features/postal/postal_configuration_store.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';
import 'package:riderbiz_mobile/features/postal/postal_resolver.dart';
import 'package:riderbiz_mobile/features/postal/postal_route_context.dart';

PostalConfigurationStore store(PostalConfigurationDatabase db) =>
    PostalConfigurationStore(
      database: db,
      reference: riderbizNavarraPostalCatalog,
      metadata: navarraPostalMetadata,
    );
PostalRouteContext villava() =>
    PostalRouteContext(countryCode: 'ES', placeIds: {'es-gdp-entidad-894'});
PostalRouteContext burlada() =>
    PostalRouteContext(countryCode: 'ES', placeIds: {'es-gdp-entidad-227'});

void main() {
  late PostalConfigurationDatabase db;
  setUp(
    () => db = PostalConfigurationDatabase.forTesting(NativeDatabase.memory()),
  );
  tearDown(() async => db.close());

  test(
    'installs the entire Drive reference in the device schema once',
    () async {
      final first = await store(db).prepare();
      final second = await store(db).prepare();
      expect(first.places.length, 979);
      expect(second.places.map((p) => p.postalCode).toSet().length, 264);
      expect(second.places.where((p) => p.requiresAddressReview).length, 4);
      expect(second.completePostalKeys, isEmpty);
      expect(await db.select(db.postalReferenceVersions).get(), hasLength(1));
      expect(await db.select(db.postalLocalityRows).get(), hasLength(979));
      expect(await db.select(db.postalAreaProfiles).get(), isEmpty);
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
    },
  );

  test(
    'fresh install uses an explicitly imported profile, then phone edits win',
    () async {
      final s = store(db);
      expect(
        (await s.loadOrCreate(initial: villava())).placeIds,
        villava().placeIds,
      );
      await s.save(burlada());
      expect(
        (await store(db).loadOrCreate(initial: villava())).placeIds,
        burlada().placeIds,
      );
      expect(await db.select(db.postalAreaProfiles).get(), hasLength(1));
    },
  );

  test(
    'new device without profile uses ES and all reference localities',
    () async {
      final profile = await store(db).loadOrCreate();
      expect(profile.countryCode, 'ES');
      expect(profile.placeIds, isEmpty);
    },
  );

  test(
    'clearing scope persists and never reimports a previous CLI selection',
    () async {
      final s = store(db);
      await s.loadOrCreate(initial: villava());
      await s.save(PostalRouteContext(countryCode: 'ES'));
      expect(
        (await store(db).loadOrCreate(initial: villava())).placeIds,
        isEmpty,
      );
    },
  );

  test(
    'unknown IDs and country are rejected without replacing saved preferences',
    () async {
      final s = store(db);
      await s.loadOrCreate(initial: villava());
      for (final invalid in [
        PostalRouteContext(countryCode: 'FR'),
        PostalRouteContext(countryCode: 'ES', placeIds: {'unknown'}),
      ]) {
        await expectLater(s.save(invalid), throwsFormatException);
      }
      expect((await s.loadOrCreate()).placeIds, villava().placeIds);
    },
  );

  test('invalid initial profile never creates a partial profile', () async {
    await expectLater(
      store(db).loadOrCreate(
        initial: PostalRouteContext(countryCode: 'ES', placeIds: {'missing'}),
      ),
      throwsFormatException,
    );
    expect(await db.select(db.postalAreaProfiles).get(), isEmpty);
    expect(await db.select(db.postalLocalityRows).get(), hasLength(979));
  });

  test(
    'malformed or unsupported saved profile blocks loading without reset',
    () async {
      final s = store(db);
      await s.loadOrCreate(initial: villava());
      for (final raw in [
        'invalid',
        '{"schema":2,"countryCode":"ES","placeIds":[]}',
        '{"schema":1,"countryCode":"ES","placeIds":["missing"]}',
      ]) {
        await db.customStatement(
          'UPDATE postal_area_profiles SET context_json=?',
          [raw],
        );
        await expectLater(store(db).loadOrCreate(), throwsFormatException);
        expect(
          (await db.select(db.postalAreaProfiles).getSingle()).contextJson,
          raw,
        );
      }
    },
  );

  test('save failure retains the previous profile', () async {
    final s = store(db);
    await s.loadOrCreate(initial: villava());
    await db.customStatement(
      "CREATE TRIGGER reject_postal_save BEFORE UPDATE ON postal_area_profiles BEGIN SELECT RAISE(ABORT,'test failure'); END;",
    );
    await expectLater(s.save(burlada()), throwsA(isA<Exception>()));
    expect((await s.loadOrCreate()).placeIds, villava().placeIds);
  });

  test('incomplete reference fails closed without dropping or silently reseeding it', () async {
    await store(db).prepare();
    await db.customStatement(
      "DELETE FROM postal_locality_rows WHERE postal_code='31610'",
    );
    await expectLater(store(db).prepare(), throwsFormatException);
    expect(await db.select(db.postalLocalityRows).get(), hasLength(978));
  });

  test(
    'changed reference row blocks the OCR even with the original row count',
    () async {
      await store(db).prepare();
      await db.customStatement(
        "UPDATE postal_locality_rows SET place_json='{}' WHERE postal_code='31610'",
      );
      await expectLater(store(db).prepare(), throwsFormatException);
      expect(await db.select(db.postalLocalityRows).get(), hasLength(979));
    },
  );

  test(
    'failed batch rolls back the version and every imported association',
    () async {
      await db.customStatement(
        "CREATE TRIGGER reject_postal_seed BEFORE INSERT ON postal_locality_rows WHEN NEW.postal_code='31610' BEGIN SELECT RAISE(ABORT,'test failure'); END;",
      );
      await expectLater(store(db).prepare(), throwsA(isA<Exception>()));
      expect(await db.select(db.postalReferenceVersions).get(), isEmpty);
      expect(await db.select(db.postalLocalityRows).get(), isEmpty);
    },
  );

  test(
    'stored catalog and reopened scope resolve the actual small-text case',
    () async {
      final s = store(db);
      await s.loadOrCreate(initial: villava());
      final profile = await store(db).loadOrCreate();
      final catalog = await store(db).prepare();
      final r = PostalResolver.resolve(
        catalog: catalog,
        countryCode: profile.countryCode,
        postalCode: '31610',
        observedLocality: 'Vittava',
        observedStreet: 'Calle Ulzama, 23, 1d',
        routePlaceIds: profile.placeIds,
      );
      expect(r.place!.locality, 'Villava / Atarrabia');
      expect(r.place!.province, 'Navarra');
      expect(r.usedRoute, isTrue);
      expect(r.usedStreet, isTrue);
    },
  );

  test(
    'selection and reference survive closing the SQLite file and reopening',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'riderbiz_postal_test_',
      );
      final file = File('${directory.path}/postal.sqlite');
      final first = PostalConfigurationDatabase.forTesting(
        NativeDatabase(file),
      );
      try {
        await store(first).loadOrCreate(initial: villava());
      } finally {
        await first.close();
      }
      final second = PostalConfigurationDatabase.forTesting(
        NativeDatabase(file),
      );
      try {
        expect(
          (await store(second).loadOrCreate()).placeIds,
          villava().placeIds,
        );
        expect((await store(second).prepare()).places.length, 979);
      } finally {
        await second.close();
        await directory.delete(recursive: true);
      }
    },
  );
}
