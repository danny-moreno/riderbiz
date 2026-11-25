import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/expense_document_views.dart';
import 'package:riderbiz_mobile/features/workspace/expense_documents.dart';
import 'package:riderbiz_mobile/features/workspace/expense_receipt.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

final receipt = ExpenseReceipt(fileId: 'receipt-12345678-1234-1234-1234-123456789abc.pdf',
  name: 'Factura.pdf', bytes: 2048, pages: 1, sha256: List.filled(64, 'a').join());
class ExportDocuments extends ExpenseDocuments {
  Set<String>? selected;
  int saves = 0, discarded = 0;
  @override bool get available => true;
  @override Future<ExpenseBundle> bundle({required String account, required String period,
    required List<WorkExpense> expenses, required Set<String> includeDocuments,
    List<String> summary = const [], String sourceCsv = ''}) async {
    selected = Set.of(includeDocuments); return ExpenseBundle('archive-id', receipt);
  }
  @override Future<bool> saveBundle(ExpenseBundle bundle) async { saves++; return saves > 1; }
  @override Future<void> discardBundle(ExpenseBundle bundle) async { discarded++; }
}
void main() {
  testWidgets('review controls PDF inclusion; save cancellation is retryable and leaves receipt intact', (tester) async {
    final docs = ExportDocuments();
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(), home: ExpenseExportScreen(
      account: 'Prueba', period: 'Hoy', documents: docs, expenses: [WorkExpense(id: 'E1', minor: 1234,
        category: 'Combustible', date: DateTime(2026, 11, 11), receipt: receipt)])));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);
    await tester.tap(find.text('Incluir PDF')); await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Generar paquete'));
    await tester.tap(find.text('Generar paquete')); await tester.pumpAndSettle();
    expect(docs.selected, isEmpty);
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).onChanged, isNull);
    await tester.ensureVisible(find.text('Guardar paquete'));
    await tester.tap(find.text('Guardar paquete')); await tester.pumpAndSettle();
    expect(find.textContaining('Paquete guardado.'), findsNothing);
    await tester.tap(find.text('Guardar paquete')); await tester.pumpAndSettle();
    expect(find.textContaining('Paquete guardado.'), findsOneWidget); expect(docs.saves, 2);
    await tester.pumpWidget(const SizedBox()); await tester.pumpAndSettle();
    expect(docs.discarded, 1); expect(tester.takeException(), isNull);
  });
}
