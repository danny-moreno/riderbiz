// Regression battery (RB-QA-001): real labels from Drive, read on the Mac by
// tool/regression/run_regression.sh into a temporary folder that is deleted
// afterwards. Prints metadata only. Skipped when RB_LABELS is not set.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';

void main() {
  final folder = Platform.environment['RB_LABELS'];
  test('real labels keep their operator and address', () {
    final expected = (jsonDecode(File('tool/regression/real_labels_expected.json').readAsStringSync())
        as Map<String, dynamic>)['labels'] as Map<String, dynamic>;
    final failures = <String>[];
    for (final entry in expected.entries) {
      final file = File('$folder/${entry.key.replaceFirst(RegExp(r'\.jpg$'), '.txt')}');
      if (!file.existsSync()) {
        failures.add('${entry.key}: missing');
        continue;
      }
      final text = file.readAsStringSync();
      final want = entry.value as Map<String, dynamic>;
      final evidence = OperatorEvidenceResolver.resolve(text: text, visualBrands: const []);
      if (evidence.label != want['operator']) failures.add('${entry.key}: operator ${evidence.label}');
      if (want['address'] != null) {
        final draft = RealLabelProbeParser.parse(text, recipientBlock: false,
            postalCatalog: riderbizNavarraPostalCatalog, countryCode: 'ES');
        if (draft.hasAddress != want['address']) failures.add('${entry.key}: address ${draft.hasAddress}');
      }
    }
    expect(failures, isEmpty);
  }, skip: folder == null ? 'Set RB_LABELS (tool/regression/run_regression.sh)' : false);
}
