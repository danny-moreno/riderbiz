import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';

const address = {
  'DIRECCION': 'Calle Ulzama, 23, 1d',
  'CP': '31610',
  'LOCALIDAD': 'Villava',
};
RealLabelProbeDraft draft(
  Map<String, String> fields, {
  bool ambiguous = false,
}) => RealLabelProbeDraft(rawText: '', fields: fields, ambiguous: ambiguous);
RealLabelProbeSnapshot snapshot(
  RealLabelProbeDraft draft, {
  bool confirmed = true,
}) => RealLabelProbeSnapshot(draft, confirmed, 0, 500);
void main() {
  test('missing every optional field still allows an accepted address', () {
    final d = draft(address);
    expect(d.hasAddress, isTrue);
    expect(snapshot(d).accepted, isTrue);
    for (final key in RealLabelProbeDraft.optionalReviewFields) {
      expect(d.shouldShowReviewField(key), isFalse);
      expect(d.fields.containsKey(key), isFalse);
    }
  });
  test('each missing optional field is independent of acceptance', () {
    for (final missing in RealLabelProbeDraft.optionalReviewFields) {
      final fields = {
        ...address,
        for (final key in RealLabelProbeDraft.optionalReviewFields)
          if (key != missing) key: 'dato opcional',
      };
      final d = draft(fields);
      expect(snapshot(d).accepted, isTrue);
      expect(d.shouldShowReviewField(missing), isFalse);
    }
  });
  test('empty optional values are omitted and never fabricated', () {
    final d = draft({...address, 'BARRIO': '', 'PROVINCIA': '   '});
    expect(snapshot(d).accepted, isTrue);
    expect(d.shouldShowReviewField('BARRIO'), isFalse);
    expect(d.shouldShowReviewField('PROVINCIA'), isFalse);
    expect(d.fields['PROVINCIA'], '   ');
  });
  test('available optional values remain visible', () {
    final d = draft({
      ...address,
      'PROVINCIA': 'Navarra',
      'MUNICIPIO': 'Villava / Atarrabia',
    });
    expect(d.shouldShowReviewField('PROVINCIA'), isTrue);
    expect(d.shouldShowReviewField('MUNICIPIO'), isTrue);
  });
  test('an absent or blank essential field cannot be accepted', () {
    for (final key in RealLabelProbeDraft.requiredAddressFields) {
      for (final fields in [
        {...address}..remove(key),
        {...address, key: ''},
        {...address, key: '   '},
      ]) {
        final d = draft(fields);
        expect(d.hasAddress, isFalse);
        expect(snapshot(d).accepted, isFalse);
        expect(d.shouldShowReviewField(key), isTrue);
      }
    }
  });
  test('one observation and ambiguous data remain unaccepted', () {
    expect(snapshot(draft(address), confirmed: false).accepted, isFalse);
    expect(snapshot(draft(address, ambiguous: true)).accepted, isFalse);
  });
  test(
    'optional differences do not restart the two-image address confirmation',
    () {
      final c = RealLabelProbeConsensus();
      expect(
        c.observe(draft(address), nowMilliseconds: 100, rotation: 90),
        isFalse,
      );
      expect(
        c.observe(
          draft({
            ...address,
            'PROVINCIA': 'Navarra',
            'BARRIO': 'dato opcional',
          }),
          nowMilliseconds: 500,
          rotation: 90,
        ),
        isTrue,
      );
    },
  );
  test(
    'postal conflict is still blocking even though province is optional',
    () {
      final d = RealLabelProbeParser.parse(
        'Persona de prueba\nCalle Ulzama, 23\n31610 Villava\nFRANCE',
        postalCatalog: riderbizNavarraPostalCatalog,
        countryCode: 'ES',
      );
      expect(d.ambiguous, isTrue);
      expect(snapshot(d).accepted, isFalse);
    },
  );
  test(
    'session accepts repeated essentials without optional OCR text',
    () async {
      var ms = 0;
      final s = RealLabelProbeSession<int>(
        recognizeText: (_) async =>
            'Persona de prueba\nCalle Ulzama, 23\n31610 Villava',
        closePort: () async {},
        clearFrame: (_) {},
        rotationOf: (_) => 90,
        onChanged: () {},
        nowMilliseconds: () => ms,
      );
      await s.recognize(1);
      expect(s.latest!.accepted, isFalse);
      ms = 500;
      await s.recognize(2);
      expect(s.latest!.accepted, isTrue);
      expect(s.latest!.draft.fields['PROVINCIA'], isNull);
      expect(s.latest!.draft.fields['BARRIO'], isNull);
      s.dispose();
    },
  );
}
