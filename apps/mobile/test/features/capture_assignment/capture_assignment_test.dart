import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/capture_assignment_database.dart';
import 'package:riderbiz_mobile/features/capture_assignment/capture_assignment_store.dart';
import 'package:riderbiz_mobile/features/capture_assignment/capture_assignment_controller.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';

const raw = 'Persona de Prueba\nCalle Mayor 7 01°-D\n31610 Villava\nSPAIN';
RealLabelProbeSnapshot reading({
  String text = raw,
  bool confirmed = true,
  String brand = 'DHL',
  bool repeated = true,
  String? piece,
}) => RealLabelProbeSnapshot(
  RealLabelProbeParser.parse(
    text,
    recipientBlock: true,
    postalCatalog: riderbizNavarraPostalCatalog,
    countryCode: 'ES',
  ),
  confirmed,
  435,
  525,
  operatorEvidence: OperatorEvidenceResolver.resolve(
    text: brand,
    visualBrands: const [],
  ),
  operatorRepeated: repeated,
  pieceKey: piece,
);

class CountFailureStore extends CaptureAssignmentStore {
  CountFailureStore({required super.database, required super.catalog});
  bool fail = true;
  @override
  Future<int> count(String loadId) async {
    if (fail) {
      fail = false;
      throw StateError('count unavailable');
    }
    return super.count(loadId);
  }
}

void main() {
  late CaptureAssignmentDatabase db;
  late CaptureAssignmentStore store;
  late CaptureLoad load;
  late String villava, burlada;
  setUp(() async {
    db = CaptureAssignmentDatabase.forTesting(NativeDatabase.memory());
    store = CaptureAssignmentStore(
      database: db,
      catalog: riderbizNavarraPostalCatalog,
    );
    load = await store.activeLoad();
    villava = capturePlaceKey(
      riderbizNavarraPostalCatalog
          .lookup('ES', '31610')
          .firstWhere((p) => p.id == 'es-gdp-entidad-894'),
    );
    burlada = capturePlaceKey(
      riderbizNavarraPostalCatalog
          .lookup('ES', '31600')
          .firstWhere((p) => p.id == 'es-gdp-entidad-227'),
    );
  });
  tearDown(() => db.close());
  Future<void> zoneA() => store.saveZone(name: 'a', placeKeys: {villava});
  Future<CaptureParcel> assign({
    RealLabelProbeSnapshot? snapshot,
    String? token,
    bool another = false,
  }) => store.assign(
    snapshot: snapshot ?? reading(),
    loadId: load.id,
    attemptId: token ?? newCaptureId(),
    anotherParcel: another,
  );
  Matcher problem(CaptureAssignmentProblem p) => throwsA(
    isA<CaptureAssignmentException>().having((e) => e.problem, 'problem', p),
  );

  test('a parcel is registered from address and postal code even without a readable recipient', () async {
    await zoneA();
    final full = reading();
    final fields = Map<String, String>.of(full.draft.fields)..remove('DESTINATARIO_CANDIDATO');
    final anonymous = RealLabelProbeSnapshot(
      RealLabelProbeDraft(
        rawText: full.draft.rawText,
        fields: fields,
        ambiguous: false,
        postalResolution: full.draft.postalResolution,
      ),
      true,
      435,
      525,
      operatorEvidence: full.operatorEvidence,
      operatorRepeated: true,
    );
    final controller = CaptureAssignmentController(store: store, loadId: load.id, onChanged: () {});
    addTearDown(controller.dispose);
    expect(controller.operatorIssue(anonymous), isNull);
    final parcel = await assign(snapshot: anonymous);
    expect(parcel.recipient, '');
    expect(parcel.street, 'Calle Mayor 7 01°-D');
    expect(parcel.postalCode, '31610');
    expect(await store.count(load.id), 1);
  });

  test(
    'zone assignment is persisted with the exact current label fields',
    () async {
      await zoneA();
      final parcel = await assign();
      expect(parcel.zoneName, 'A');
      expect(parcel.recipient, isEmpty); // DEC-2026-008: never stored
      expect(parcel.street, 'Calle Mayor 7 01°-D');
      expect(parcel.postalCode, '31610');
      expect(parcel.locality, 'Villava / Atarrabia');
      expect(parcel.visibleBrandId, 'dhl');
      expect(await store.count(load.id), 1);
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
    },
  );
  test('missing zones never cause an invented default zone', () async {
    await expectLater(assign(), problem(CaptureAssignmentProblem.noZone));
    expect(await store.count(load.id), 0);
  });
  test('one locality and postcode cannot overlap two zones', () async {
    await zoneA();
    await expectLater(
      store.saveZone(name: 'B', placeKeys: {villava}),
      problem(CaptureAssignmentProblem.overlappingZone),
    );
    expect(await store.zones(), hasLength(1));
  });
  test('Burlada 31600 is assigned independently from Villava 31610', () async {
    await zoneA();
    await store.saveZone(name: 'B', placeKeys: {burlada});
    final p = await assign(
      snapshot: reading(
        text: 'Otra Persona\nCalle Mayor 2\n31600 Burlada\nSPAIN',
      ),
    );
    expect(p.zoneName, 'B');
    expect(p.postalCode, '31600');
  });
  test(
    'zone names and unknown coverage are validated before writing',
    () async {
      for (final name in ['', '  ', 'a' * 25, '<script>']) {
        await expectLater(
          store.saveZone(name: name, placeKeys: {villava}),
          problem(CaptureAssignmentProblem.invalidZone),
        );
      }
      await expectLater(
        store.saveZone(name: 'A', placeKeys: {'ES:31610:unknown'}),
        problem(CaptureAssignmentProblem.invalidZone),
      );
      expect(await store.zones(), isEmpty);
    },
  );
  test(
    'same internal attempt is idempotent, even when explicitly retried',
    () async {
      await zoneA();
      final token = newCaptureId();
      final a = await assign(token: token), b = await assign(token: token);
      expect(a.id, b.id);
      expect(await store.count(load.id), 1);
    },
  );
  test(
    'an attempt identifier cannot be reused for different label fields',
    () async {
      await zoneA();
      final token = newCaptureId();
      await assign(token: token);
      await expectLater(
        assign(
          token: token,
          snapshot: reading(text: raw.replaceFirst('01°', '02°')),
        ),
        problem(CaptureAssignmentProblem.changedAttempt),
      );
      expect(await store.count(load.id), 1);
    },
  );
  test(
    'a re-read with another name reading or spacing is the same package (counter 1, 2, 2)',
    () async {
      await zoneA();
      await assign();
      await expectLater(
        assign(snapshot: reading(text: raw.replaceFirst('Persona de Prueba', 'Persona Prveba')
            .replaceFirst('Calle Mayor 7 01°-D', 'Calle Mayor 7, 01°-D'))),
        problem(CaptureAssignmentProblem.duplicateAddress),
      );
      expect(await store.count(load.id), 1);
    },
  );
  test(
    'another reference number read differently never saves a second parcel alone (24/11/2026)',
    () async {
      await zoneA();
      await assign(snapshot: reading(piece: 'X:h0000000000000001'));
      await expectLater(
        assign(snapshot: reading(piece: 'X:h0000000000000002')),
        problem(CaptureAssignmentProblem.duplicateAddress),
      );
      expect(await store.count(load.id), 1);
    },
  );
  test(
    'different package codes with a known format are two parcels',
    () async {
      await zoneA();
      await assign(snapshot: reading(piece: 'T:h0000000000000001'));
      await assign(snapshot: reading(piece: 'T:h0000000000000002'));
      expect(await store.count(load.id), 2);
    },
  );
  test(
    'the same address needs an explicit decision for a second physical parcel',
    () async {
      await zoneA();
      await assign();
      await expectLater(
        assign(),
        problem(CaptureAssignmentProblem.duplicateAddress),
      );
      final second = await assign(another: true);
      expect(second.id, isNot((await store.parcels(load.id)).last.id));
      expect(await store.count(load.id), 2);
    },
  );
  test('two concurrent retry calls cannot create two records', () async {
    await zoneA();
    final token = newCaptureId();
    final p = await Future.wait([assign(token: token), assign(token: token)]);
    expect(p.map((e) => e.id).toSet(), hasLength(1));
    expect(await store.count(load.id), 1);
  });
  test('unconfirmed or partial text is never assigned', () async {
    await zoneA();
    await expectLater(
      assign(snapshot: reading(confirmed: false)),
      problem(CaptureAssignmentProblem.unconfirmed),
    );
    await expectLater(
      assign(snapshot: reading(text: '31610 Villava\nSPAIN')),
      problem(CaptureAssignmentProblem.unconfirmed),
    );
    expect(await store.count(load.id), 0);
  });
  test(
    'unknown conflicting or un-repeated brands cannot be assigned',
    () async {
      await zoneA();
      for (final r in [
        reading(brand: ''),
        reading(brand: 'DHL GLS'),
        reading(repeated: false),
      ]) {
        await expectLater(
          assign(snapshot: r),
          problem(CaptureAssignmentProblem.operatorUnconfirmed),
        );
      }
    },
  );
  test('optional province and neighborhood are not required', () async {
    await zoneA();
    final original = reading();
    final fields = {...original.draft.fields}
      ..remove('PROVINCIA')
      ..remove('BARRIO');
    final snapshot = RealLabelProbeSnapshot(
      RealLabelProbeDraft(
        rawText: raw,
        fields: fields,
        ambiguous: false,
        postalResolution: original.draft.postalResolution,
      ),
      true,
      0,
      500,
      operatorEvidence: original.operatorEvidence,
      operatorRepeated: true,
    );
    final parcel = await assign(snapshot: snapshot);
    expect(parcel.province, isNull);
  });
  test(
    'a new load resets its count without deleting previous parcels',
    () async {
      await zoneA();
      await assign();
      final next = await store.startNewLoad();
      expect(await store.count(next.id), 0);
      expect(await store.count(load.id), 1);
      await expectLater(
        assign(),
        problem(CaptureAssignmentProblem.inactiveLoad),
      );
      expect((await store.activeLoad()).id, next.id);
    },
  );
  test(
    'editing zone coverage and name preserves existing parcel snapshots',
    () async {
      await zoneA();
      final first = await assign();
      final zone = (await store.zones()).single;
      await store.saveZone(id: zone.zone.id, name: 'C', placeKeys: {});
      expect((await store.parcels(load.id)).single.zoneName, 'A');
      await expectLater(
        assign(snapshot: reading(text: raw.replaceFirst('01°', '02°'))),
        problem(CaptureAssignmentProblem.noZone),
      );
      await store.saveZone(name: 'B', placeKeys: {villava});
      expect((await store.parcels(load.id)).single.id, first.id);
    },
  );
  test(
    'capture schema has no tariff delivery or raw OCR transcript fields',
    () async {
      final rows = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type='table'")
          .get();
      expect(
        rows.map((r) => r.read<String>('name')),
        isNot(contains('synthetic_packages')),
      );
      final columns = await db
          .customSelect('PRAGMA table_info(capture_parcels)')
          .get();
      final names = columns.map((r) => r.read<String>('name'));
      for (final name in [
        'raw_text',
        'delivered_at',
        'tariff_id',
        'external_reference',
      ]) {
        expect(names, isNot(contains(name)));
      }
    },
  );
  test('zones load and parcels survive database close and reopen', () async {
    final temp = await Directory.systemTemp.createTemp('rb030_persistence_');
    try {
      final file = File('${temp.path}/capture.sqlite');
      final first = CaptureAssignmentDatabase.forTesting(NativeDatabase(file));
      final a = CaptureAssignmentStore(
        database: first,
        catalog: riderbizNavarraPostalCatalog,
      );
      await a.saveZone(name: 'A', placeKeys: {villava});
      final active = await a.activeLoad();
      await a.assign(
        snapshot: reading(),
        loadId: active.id,
        attemptId: newCaptureId(),
      );
      await first.close();
      final second = CaptureAssignmentDatabase.forTesting(NativeDatabase(file));
      final b = CaptureAssignmentStore(
        database: second,
        catalog: riderbizNavarraPostalCatalog,
      );
      expect((await b.activeLoad()).id, active.id);
      expect(await b.count(active.id), 1);
      expect((await b.zones()).single.zone.name, 'A');
      await second.close();
    } finally {
      await temp.delete(recursive: true);
    }
  });
  test(
    'controller admits two fresh confirmed reads automatically exactly once',
    () async {
      await zoneA();
      var ms = 0, saved = 0;
      final c = CaptureAssignmentController(
        store: store,
        loadId: load.id,
        onChanged: () {},
        onSaved: (_, _) => saved++,
      );
      final session = RealLabelProbeSession<int>(
        recognizeText: (_) async => '',
        recognizeTemplateText: (_) async => const TemplateOcrRead(
          raw,
          recipientBlock: true,
          operatorText: 'DHL',
          brandId: 'dhl',
        ),
        closePort: () async {},
        clearFrame: (_) {},
        rotationOf: (_) => 90,
        onChanged: () {},
        nowMilliseconds: () => ms,
        postalCatalog: riderbizNavarraPostalCatalog,
        countryCode: 'ES',
      );
      await session.recognize(1);
      await c.observe(session.latest);
      expect(c.count, 0);
      ms = 525;
      await session.recognize(2);
      await c.observe(session.latest);
      expect(c.count, 1);
      for (var i = 0; i < 10; i++) {
        await c.observe(session.latest);
      }
      expect(c.count, 1);
      expect(saved, 1);
      session.dispose();
      c.dispose();
    },
  );
  test(
    'a second physical parcel at the same address is an explicit action',
    () async {
      await zoneA();
      final c = CaptureAssignmentController(
        store: store,
        loadId: load.id,
        onChanged: () {},
      );
      await c.observe(reading());
      expect(c.canRegisterAnother(reading()), isTrue);
      expect(c.canRegisterAnother(reading(confirmed: false)), isFalse);
      await c.registerAnother(reading());
      expect(c.count, 2);
      c.dispose();
    },
  );
  test(
    'a missing zone does not notify success or change the counter',
    () async {
      var saved = 0;
      final c = CaptureAssignmentController(
        store: store,
        loadId: load.id,
        onChanged: () {},
        onSaved: (_, _) => saved++,
      );
      await c.observe(reading());
      expect(c.problem, CaptureAssignmentProblem.noZone);
      expect(c.count, 0);
      expect(saved, 0);
      expect(c.needsRetry, isFalse);
      c.dispose();
    },
  );
  test(
    'failed writes keep the count and can retry without another admission',
    () async {
      await zoneA();
      await db.customStatement(
        "CREATE TRIGGER fail_capture BEFORE INSERT ON capture_parcels BEGIN SELECT RAISE(ABORT, 'storage unavailable'); END",
      );
      final c = CaptureAssignmentController(
        store: store,
        loadId: load.id,
        onChanged: () {},
      );
      await c.observe(reading());
      expect(c.needsRetry, isTrue);
      expect(c.count, 0);
      await db.customStatement('DROP TRIGGER fail_capture');
      await c.retry();
      expect(c.needsRetry, isFalse);
      expect(c.count, 1);
      c.dispose();
    },
  );
  test(
    'retry retains the explicit authorization for another identical parcel',
    () async {
      await zoneA();
      final c = CaptureAssignmentController(
        store: store,
        loadId: load.id,
        onChanged: () {},
      );
      await c.observe(reading());
      expect(c.count, 1);
      await db.customStatement(
        "CREATE TRIGGER fail_capture BEFORE INSERT ON capture_parcels BEGIN SELECT RAISE(ABORT, 'storage unavailable'); END",
      );
      await c.registerAnother(reading());
      expect(c.needsRetry, isTrue);
      expect(c.count, 1);
      await db.customStatement('DROP TRIGGER fail_capture');
      await c.retry();
      expect(c.count, 2);
      expect(c.needsRetry, isFalse);
      c.dispose();
    },
  );
  test(
    'an unknown zone can be configured before the same address is read again',
    () async {
      final c = CaptureAssignmentController(
        store: store,
        loadId: load.id,
        onChanged: () {},
      );
      await c.observe(reading());
      expect(c.count, 0);
      await zoneA();
      c.readAgain();
      await c.observe(reading());
      expect(c.count, 1);
      c.dispose();
    },
  );
  test(
    'retry after a committed insert and failed count does not double count',
    () async {
      await zoneA();
      final flaky = CountFailureStore(
        database: db,
        catalog: riderbizNavarraPostalCatalog,
      );
      var saved = 0;
      final c = CaptureAssignmentController(
        store: flaky,
        loadId: load.id,
        onChanged: () {},
        onSaved: (_, _) => saved++,
      );
      await c.observe(reading());
      expect(c.needsRetry, isTrue);
      expect(c.count, 0);
      expect(await store.count(load.id), 1);
      expect(saved, 0);
      await c.retry();
      expect(c.count, 1);
      expect(saved, 1);
      c.dispose();
    },
  );
}
