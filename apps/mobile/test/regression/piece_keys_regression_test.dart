import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';
void main() {
  final folder = Platform.environment['RB_LABELS'];
  // DEC-2026-009: every real label gets a package code and no two are equal.
  test('real labels get distinct package codes', () {
    final keys = <String>[];
    for (final f in Directory(folder!).listSync().whereType<File>()) {
      final t = f.readAsStringSync();
      final k = printedPieceKey(t.toUpperCase());
      final op = OperatorEvidenceResolver.resolve(text: t, visualBrands: const []).label;
      // ignore: avoid_print
      print('PIECE operator=$op type=${k == null ? 'none' : k.substring(0, 1)}');
      if (k != null) keys.add(k);
    }
    // ignore: avoid_print
    print('PIECE distinct=${keys.toSet().length} of ${keys.length}');
    expect(keys.length, Directory(folder).listSync().whereType<File>().length);
    expect(keys.toSet().length, keys.length);
  }, skip: folder == null ? 'Set RB_LABELS (tool/regression/run_regression.sh)' : false);
}
