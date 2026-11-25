import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

void main() {
  test('DEC-2026-008: names saved by earlier versions are erased on load and never written back', () async {
    String? saved;
    final writer = WorkspaceStore(readData: () async => saved, writeData: (s) async => saved = s);
    await writer.saveJobs([<String, dynamic>{'id': 1, 'status': 'pending', 'address': 'Calle Mayor 7'}]);
    // Simulate data written by an earlier version, with a name.
    final old = jsonDecode(saved!) as Map<String, dynamic>;
    (old['jobs'] as List).first['recipient'] = 'Nombre de prueba';
    old['workloadHistory'] = [{'id': 'L0', 'jobs': [{'id': 2, 'recipient': 'Nombre de prueba'}]}];
    saved = jsonEncode(old);
    final store = WorkspaceStore(readData: () async => saved, writeData: (s) async => saved = s);
    await store.load();
    expect(store.jobs.single.containsKey('recipient'), isFalse);
    expect(saved, isNot(contains('Nombre de prueba')));
  });
}
