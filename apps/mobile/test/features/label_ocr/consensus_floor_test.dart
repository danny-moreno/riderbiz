import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';

// Test 27/11/2026: a faint «1D» read as «10» in alternate frames never agreed
// (Correos Express, 15 s). That pair agrees; any other floor still differs.
void main() {
  RealLabelProbeDraft d(String street) => RealLabelProbeParser.parse('PERSONA\n$street\n31610 VILLAVA',
      recipientBlock: true, postalCatalog: riderbizNavarraPostalCatalog, countryCode: 'ES');
  test('1D and 10 agree', () {
    final c = RealLabelProbeConsensus();
    expect(c.observe(d('CALLE ULZAMA 7, 1D'), nowMilliseconds: 0, rotation: 0), isFalse);
    expect(c.observe(d('CALLE ULZAMA 7, 10'), nowMilliseconds: 500, rotation: 0), isTrue);
  });
  test('another floor never agrees', () {
    final c = RealLabelProbeConsensus();
    expect(c.observe(d('CALLE ULZAMA 7, 1D'), nowMilliseconds: 0, rotation: 0), isFalse);
    expect(c.observe(d('CALLE ULZAMA 7, 2D'), nowMilliseconds: 500, rotation: 0), isFalse);
  });
}
