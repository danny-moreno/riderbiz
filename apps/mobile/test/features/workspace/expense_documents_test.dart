import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/expense_documents.dart';
import 'package:riderbiz_mobile/features/workspace/expense_receipt.dart';
import 'package:riderbiz_mobile/features/workspace/workday_summary.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

final receipt = ExpenseReceipt(fileId: 'receipt-12345678-1234-1234-1234-123456789abc.pdf',
  name: 'Factura.pdf', bytes: 2048, pages: 2, sha256: List.filled(64, 'a').join());
WorkExpense expense(String id, {bool pdf = true}) => WorkExpense(id: id, minor: 1234,
  category: 'Combustible', date: DateTime(2026, 11, 11), note: '=SUM(A1)', receipt: pdf ? receipt : null);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const documents = ExpenseDocuments();
  final calls = <MethodCall>[];
  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      ExpenseDocuments.channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'scanPdf' => receipt.toJson(), 'importPdf' => null,
          'buildBundle' => {'archiveId': 'archive-12345678-1234-1234-1234-123456789abc.zip',
            'report': {...receipt.toJson(), 'fileId': 'report-12345678-1234-1234-1234-123456789abc.pdf'}},
          'saveBundle' => false, _ => null,
        };
      });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
    .setMockMethodCallHandler(ExpenseDocuments.channel, null));

  test('receipt survives persistence and frozen close without changing cents or legacy expenses', () async {
    String? saved;
    final store = WorkspaceStore(readData: () async => saved, writeData: (value) async { saved = value; });
    addTearDown(store.dispose);
    await store.addExpense(expense('E1'));
    final reopened = WorkspaceStore(readData: () async => saved, writeData: (_) async {});
    addTearDown(reopened.dispose); await reopened.load();
    expect(reopened.expenses.single.receipt!.toJson(), receipt.toJson());
    expect(reopened.expenses.single.minor, 1234);
    final old = WorkExpense.fromJson({...expense('OLD', pdf: false).toJson()});
    expect(old.receipt, isNull);
    final close = WorkdaySummary.build(id: 'DAY', worker: 'Prueba',
      jobs: [{'id': 'P1', 'kind': 'delivery', 'status': 'absent', 'returnedToOperator': true}],
      expenses: reopened.expenses, at: DateTime(2026, 11, 11, 18), simulation: false, role: 'owner');
    final frozen = jsonDecode(jsonEncode(close)) as Map;
    expect(frozen['expensesMinor'], 1234);
    expect(((frozen['expenses'] as List).single as Map)['receipt'], receipt.toJson());
  });
  test('receipt rejects arbitrary paths and invalid fingerprints', () {
    for (final change in [ {'fileId': '../../invoice.pdf'}, {'sha256': 'wrong'}, {'pages': 0}, {'bytes': -1} ]) {
      expect(() => ExpenseReceipt.fromJson({...receipt.toJson(), ...change}), throwsFormatException);
    }
  });
  test('native scan returns managed PDF while import cancellation returns no document', () async {
    expect((await documents.acquire(scan: true))!.toJson(), receipt.toJson());
    expect(await documents.acquire(scan: false), isNull);
    await documents.verify(receipt);
    expect(calls.map((c) => c.method), ['scanPdf', 'importPdf', 'verifyPdf']);
  });
  test('bundle links only selected PDFs, preserves exact cents, escapes CSV and marks simulation', () async {
    final bundle = await documents.bundle(account: 'SIMULACIÓN · Prueba', period: 'Hoy',
      expenses: [expense('E1'), expense('E2')], includeDocuments: {'E2'}, summary: ['Resultado: 0,00 €']);
    final args = calls.single.arguments as Map;
    final entries = args['expenses'] as List;
    expect(entries.first['reference'], 'G001'); expect(entries.first.containsKey('receipt'), isFalse);
    expect(entries.last['document'], 'justificantes/G002.pdf');
    expect(entries.last['receipt'], receipt.toJson());
    expect(args['csv'], contains('"12.34";"EUR";"\'=SUM(A1)"'));
    expect(args['csv'], contains('SIMULACIÓN · Datos ficticios'));
    expect(args['total'], '24,68 €');
    expect(await documents.saveBundle(bundle), isFalse);
    await documents.discardBundle(bundle);
    expect(calls.last.method, 'deleteBundle');
  });
  test('duplicate expense IDs stop export before native file creation', () async {
    await expectLater(documents.bundle(account: 'Prueba', period: 'Hoy',
      expenses: [expense('DUP'), expense('DUP')], includeDocuments: {}), throwsStateError);
    expect(calls, isEmpty);
  });
}
