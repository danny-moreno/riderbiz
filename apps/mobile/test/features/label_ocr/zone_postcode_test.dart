import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';
import 'package:riderbiz_mobile/real_label_probe_main.dart' show zoneStreetKey;

// Danny, 01/12/2026: street and portal found in a single zone complete the
// reading with that zone's postcode; several zones take nothing.
void main() {
  Future<RealLabelProbeSnapshot> read(List<String> zones) async {
    var now = 0;
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '',
      recognizeTemplateText: (_) async => const TemplateOcrRead('PERSONA PRUEBA\nCALLE MAYOR 12',
          recipientBlock: true, operatorTextOnly: true, operatorText: 'GLS'),
      closePort: () async {}, clearFrame: (_) {}, rotationOf: (_) => 0,
      onChanged: () {}, nowMilliseconds: () => now,
      postalCatalog: riderbizNavarraPostalCatalog, countryCode: 'ES',
      zonePostcodes: (_) => zones,
    );
    addTearDown(session.dispose);
    now += 300;
    await session.recognize(now);
    return session.latest!;
  }

  test('a single zone gives its postcode, marked as taken from the zone', () async {
    final s = await read(['31600']);
    expect(s.draft.hasAddress, isTrue);
    expect(s.draft.fields['CP'], '31600');
    expect(s.draft.fields['CP_ZONA'], '1');
    expect(s.draft.fields['DIRECCION'], contains('12'));
  });
  test('several zones: no postcode is taken', () async {
    final s = await read(['31600', '31610']);
    expect(s.draft.hasAddress, isFalse);
  });
  test('one locality choice per street and portal, whatever the spelling', () {
    expect(zoneStreetKey('C/ Mayor, 12, 1D'), zoneStreetKey('CALLE MAYOR 12'));
    expect(zoneStreetKey('Calle Mayor 14'), isNot(zoneStreetKey('Calle Mayor 12')));
  });
}
