// RB-QA-001 · Failures seen on the phone on 24/11/2026, with every label for
// the same address (Danny's test set). Synthetic address and codes only.
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/capture_assignment_database.dart';
import 'package:riderbiz_mobile/features/capture_assignment/capture_assignment_store.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';
import 'package:riderbiz_mobile/real_label_probe_main.dart' show labelLeftFrame;

const _address = 'PERSONA DE PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA';

/// A session fed with template reads; each read is one camera frame.
class _Reader {
  _Reader() {
    session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '',
      recognizeTemplateText: (_) async => TemplateOcrRead(text,
          recipientBlock: true, operatorTextOnly: true, operatorText: operator, pieceKey: piece),
      closePort: () async {}, clearFrame: (_) {}, rotationOf: (_) => 0,
      onChanged: () {}, nowMilliseconds: () => now,
    );
  }
  late final RealLabelProbeSession<int> session;
  String text = _address, operator = '';
  String? piece;
  int now = 0;
  Future<RealLabelProbeSnapshot> frame({int gap = 400}) async {
    now += gap;
    await session.recognize(now);
    return session.latest!;
  }
}

void main() {
  test('Ecoscooting after a GLS of the same address is never saved as GLS', () async {
    final r = _Reader();
    addTearDown(r.session.dispose);
    r.operator = 'GLS';
    await r.frame();
    await r.frame();
    r.session.forgetCarrier(); // the GLS label left the camera
    r.operator = '';
    final eco = await r.frame(gap: 5600); // Ecoscooting with its logo not read yet
    expect(eco.operatorEvidence.brand?.id, isNot('gls'));
  });

  test('a plain GLS after a GLS (Logisfashion) does not take «Logisfashion»', () async {
    final r = _Reader();
    addTearDown(r.session.dispose);
    r.operator = 'GLS\nLogisfashion';
    r.piece = 'X:h0000000000000001';
    final logis = await r.frame();
    expect(logis.operatorEvidence.label, 'GLS (Logisfashion)');
    r.session.clear(); // saved
    r.session.forgetCarrier(); // left
    r.operator = 'GLS';
    r.piece = 'T:h0000000000000002';
    final plain = await r.frame();
    expect(plain.operatorEvidence.label, 'GLS');
  });

  test('Ecoscooting keeps «(Cainiao)» for the whole label once Cainiao is read', () async {
    final r = _Reader();
    addTearDown(r.session.dispose);
    r.operator = 'Ecoscooting\nCainiao';
    final first = await r.frame();
    expect(first.operatorEvidence.label, 'Ecoscooting (Cainiao)');
    r.operator = 'Ecoscooting';
    final later = await r.frame(gap: 5000);
    expect(later.operatorEvidence.label, 'Ecoscooting (Cainiao)');
    r.session.forgetCarrier();
    final next = await r.frame();
    expect(next.operatorEvidence.label, 'Ecoscooting');
  });

  test('label leaving: a lost CP is the same label; an empty frame, another code or operator is a new one', () {
    const full = {'DIRECCION': 'x', 'CP': '31610', 'LOCALIDAD': 'y'};
    // GLS saved twice: one frame lost the CP.
    expect(labelLeftFrame({'DIRECCION': 'x'}, null, 'T:h1'), isFalse);
    // Amazon blocked: one empty frame between two labels is enough.
    expect(labelLeftFrame(const {}, null, 'A:1'), isTrue);
    expect(labelLeftFrame(full, 'A:2', 'A:1'), isTrue);
    // Correos Express blocked after Ecoscooting, same address.
    expect(labelLeftFrame(full, null, null, operator: 'correos_express', savedOperator: 'ecoscooting'), isTrue);
  });

  test('the test set in order: each label counts once; re-reads never add a package', () async {
    final db = CaptureAssignmentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = CaptureAssignmentStore(database: db, catalog: riderbizNavarraPostalCatalog);
    final load = await store.activeLoad();
    final place = riderbizNavarraPostalCatalog.lookup('ES', '31610').first;
    await store.saveZone(name: 'A', placeKeys: {capturePlaceKey(place)});
    final draft = RealLabelProbeParser.parse(_address,
        recipientBlock: true, postalCatalog: riderbizNavarraPostalCatalog, countryCode: 'ES');
    RealLabelProbeSnapshot label(String operator, String? piece) => RealLabelProbeSnapshot(draft, true, 10, 400,
        operatorRepeated: true, pieceKey: piece,
        operatorEvidence: OperatorEvidenceResolver.resolve(text: operator, visualBrands: const []));
    Future<Object?> save(RealLabelProbeSnapshot s, {bool another = false}) async {
      try {
        await store.assign(snapshot: s, loadId: load.id, attemptId: newCaptureId(), anotherParcel: another);
        return null;
      } on CaptureAssignmentException catch (e) {
        return e.problem;
      }
    }
    // Danny's order: DHL, CTT, Amazon, Amazon, GLS (Logisfashion), GLS, Ecoscooting, Correos Express.
    final set = [
      label('DHL', 'T:h0000000000000001'),
      label('CTT EXPRESS', null),
      label('AMAZON', 'A:0001'),
      label('AMAZON', 'A:0002'),
      // Both GLS without any code read (as on the phone): told apart by origin.
      label('GLS\nLOGISFASHION', null),
      label('GLS', null),
      label('ECOSCOOTING', null),
      label('CORREOS EXPRESS', null),
    ];
    for (final s in set) {
      expect(await save(s), isNull, reason: s.operatorEvidence.label);
    }
    expect(await store.count(load.id), 8);
    // Re-read of a label with a package code: «ya leído», nothing added.
    expect(await save(set[0]), CaptureAssignmentProblem.duplicatePiece);
    // Re-read of either GLS: asks, nothing added.
    expect(await save(set[4]), CaptureAssignmentProblem.duplicateAddress);
    expect(await save(set[5]), CaptureAssignmentProblem.duplicateAddress);
    // Re-read with only another reference number read differently: ask, nothing added.
    expect(await save(label('GLS', 'X:h0000000000000009')), CaptureAssignmentProblem.duplicateAddress);
    // Re-read without any code: ask, nothing added.
    expect(await save(label('CTT EXPRESS', null)), CaptureAssignmentProblem.duplicateAddress);
    expect(await store.count(load.id), 8);
  });

  test('the same CTT read again with a street letter misread is not a new package (27/11/2026)', () async {
    final db = CaptureAssignmentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = CaptureAssignmentStore(database: db, catalog: riderbizNavarraPostalCatalog);
    final load = await store.activeLoad();
    final place = riderbizNavarraPostalCatalog.lookup('ES', '31610').first;
    await store.saveZone(name: 'A', placeKeys: {capturePlaceKey(place)});
    RealLabelProbeSnapshot ctt(String street) => RealLabelProbeSnapshot(
        RealLabelProbeParser.parse('PERSONA DE PRUEBA\n$street\n31610 VILLAVA',
            recipientBlock: true, postalCatalog: riderbizNavarraPostalCatalog, countryCode: 'ES'),
        true, 10, 400, operatorRepeated: true,
        operatorEvidence: OperatorEvidenceResolver.resolve(text: 'CTT EXPRESS', visualBrands: const []));
    Future<Object?> save(RealLabelProbeSnapshot s) async {
      try {
        await store.assign(snapshot: s, loadId: load.id, attemptId: newCaptureId());
        return null;
      } on CaptureAssignmentException catch (e) {
        return e.problem;
      }
    }
    expect(await save(ctt('CALLE MAYOR 12')), isNull);
    expect(await save(ctt('CALLE MAYDR 12')), CaptureAssignmentProblem.duplicateAddress);
    expect(await save(ctt('CALLE NAVARRERIA 12')), isNull); // another street: another package
    expect(await save(ctt('CALLE MAYOR 14')), isNull); // another portal: another package
    expect(await store.count(load.id), 3);
  });
}
