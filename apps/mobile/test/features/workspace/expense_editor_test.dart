import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/expense_editor.dart';
import 'package:riderbiz_mobile/features/workspace/expense_documents.dart';
import 'package:riderbiz_mobile/features/workspace/expense_receipt.dart';
import 'package:riderbiz_mobile/features/workspace/ticket_reading.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

class Documents extends ExpenseDocuments {
  ExpenseReceipt? next;
  final deleted = <String>[];
  int scans = 0, verifies = 0;
  @override bool get available => true;
  @override Future<ExpenseReceipt?> acquire({required bool scan}) async { scans++; return next; }
  @override Future<TicketReading> readTicket(ExpenseReceipt receipt) async => const TicketReading();
  @override Future<void> verify(ExpenseReceipt receipt) async { verifies++; }
  @override Future<void> discard(ExpenseReceipt receipt) async { deleted.add(receipt.fileId); }
}
Widget app(Widget child, {bool dark = false, double scale = 1}) => MaterialApp(
  theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
  builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(
    textScaler: TextScaler.linear(scale), disableAnimations: true), child: child!), home: child);

Future<void> revealSave(WidgetTester tester) async {
  tester.testTextInput.hide();
  final scroll = find.descendant(of: find.byKey(const Key('expense-form')), matching: find.byType(Scrollable)).first;
  await tester.scrollUntilVisible(find.byKey(const Key('expense-save')), 180, scrollable: scroll);
  await tester.pumpAndSettle();
}

Future<void> tapDocumentAction(WidgetTester tester, String key) async {
  tester.testTextInput.hide();
  await tester.pumpAndSettle();
  final action = find.byKey(Key(key));
  final scroll = find.descendant(of: find.byKey(const Key('expense-form')),
    matching: find.byType(Scrollable)).first;
  await tester.scrollUntilVisible(action, 160, scrollable: scroll);
  // Scrolling to a cached child can schedule layout after ensureVisible.
  // Complete that frame before measuring or dispatching the pointer.
  await tester.pumpAndSettle();
  expect(action.hitTestable(), findsOneWidget);
  await tester.tap(action);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Poppins');
    for (final name in ['Poppins-Regular.ttf', 'Poppins-SemiBold.ttf', 'Poppins-Bold.ttf']) {
      loader.addFont(rootBundle.load('assets/fonts/$name'));
    }
    await loader.load();
  });
  for (final width in [320.0, 390.0]) {
    for (final dark in [false, true]) {
      testWidgets('saving is inline with observations and no trailing spacer band', (tester) async {
    final store = WorkspaceStore(memoryOnly: true); addTearDown(store.dispose);
    await tester.pumpWidget(app(ExpenseEditor(store: store, documents: Documents())));
    await tester.pumpAndSettle(); await revealSave(tester);
    final list = tester.widget<ListView>(find.byKey(const Key('expense-form')));
    expect((list.padding! as EdgeInsets).bottom, 8);
    final save = find.byKey(const Key('expense-save'));
    expect(tester.widget<Scaffold>(find.byKey(const Key('expense-editor'))).bottomNavigationBar, isNull);
    final note = find.byKey(const Key('expense-note'));
    expect(tester.getRect(save).top, greaterThan(tester.getRect(note).bottom));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  for (final scale in [1.0, 2.0]) {
        testWidgets('expense form remains usable width=$width dark=$dark scale=$scale', (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 800));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final store = WorkspaceStore(memoryOnly: true)..name = 'Prueba'; addTearDown(store.dispose);
          await tester.pumpWidget(app(ExpenseEditor(store: store, documents: Documents()), dark: dark, scale: scale));
          await tester.pumpAndSettle();
          final save = find.byKey(const Key('expense-save'));
          expect(tester.widget<Scaffold>(find.byKey(const Key('expense-editor'))).bottomNavigationBar, isNull);
          await tester.enterText(find.byKey(const Key('expense-amount')), '12,34');
          final scroll = find.descendant(of: find.byKey(const Key('expense-form')), matching: find.byType(Scrollable)).first;
          for (final key in ['expense-category-Reparaciones', 'expense-scan', 'expense-note']) {
            await tester.scrollUntilVisible(find.byKey(Key(key)), 180, scrollable: scroll);
            await tester.pumpAndSettle();
            expect(find.byKey(Key(key)).hitTestable(), findsOneWidget);
          }
          await revealSave(tester);
          expect(tester.getRect(save).bottom, lessThanOrEqualTo(800));
          expect(tester.getSize(save).height, greaterThanOrEqualTo(48));
          expect(tester.getRect(save).top, greaterThan(tester.getRect(find.byKey(const Key('expense-note'))).bottom));
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox()); await tester.pumpAndSettle();
        });
      }
    }
  }
  for (final scale in [1.0, 2.0]) {
    testWidgets('category labels are centered intact at scale=$scale', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = WorkspaceStore(memoryOnly: true); addTearDown(store.dispose);
      await tester.pumpWidget(app(ExpenseEditor(store: store), scale: scale));
      await tester.pumpAndSettle();
      final scroll = find.descendant(of: find.byKey(const Key('expense-form')), matching: find.byType(Scrollable)).first;
      final centers = <double>[];
      for (final label in ['Combustible', 'Reparaciones', 'Otros gastos']) {
        final button = find.byKey(ValueKey('expense-category-$label'));
        await tester.scrollUntilVisible(button, 160, scrollable: scroll);
        await tester.pumpAndSettle();
        final text = find.descendant(of: button, matching: find.text(label));
        final paragraph = tester.renderObject<RenderParagraph>(text);
        expect(paragraph.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(paragraph.size.width + .1));
        expect(tester.widget<Text>(text).textAlign, TextAlign.center);
        expect(tester.widget<Text>(text).maxLines, 1);
        centers.add(tester.getCenter(button).dx);
      }
      if (scale == 1) {
        expect(centers[0], lessThan(centers[1]));
        expect(centers[1], lessThan(centers[2]));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets('inline save can be scrolled into view above the software keyboard', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = WorkspaceStore(memoryOnly: true); addTearDown(store.dispose);
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(), builder: (context, child) =>
      MediaQuery(data: MediaQuery.of(context).copyWith(viewInsets: const EdgeInsets.only(bottom: 260)), child: child!),
      home: ExpenseEditor(store: store, documents: Documents())));
    await tester.pumpAndSettle();
    await revealSave(tester);
    expect(tester.getRect(find.byKey(const Key('expense-save'))).bottom, lessThanOrEqualTo(540));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox()); await tester.pumpAndSettle();
  });
  testWidgets('save waits for persistence, prevents repeats and retains PDF through retry', (tester) async {
    final gate = Completer<void>(); var writes = 0;
    final store = WorkspaceStore(readData: () async => null, writeData: (_) async {
      writes++; if (writes == 1) { await gate.future; throw StateError('disk'); }
    })..name = 'Prueba'; addTearDown(store.dispose);
    final docs = Documents()..next = ExpenseReceipt(fileId: 'receipt-12345678-1234-1234-1234-123456789abc.pdf',
      name: 'Factura.pdf', bytes: 200, pages: 1, sha256: List.filled(64, 'a').join());
    await tester.pumpWidget(app(Builder(builder: (context) => Scaffold(body: TextButton(
      child: const Text('Abrir'), onPressed: () => Navigator.push<void>(context, MaterialPageRoute<void>(
        builder: (_) => ExpenseEditor(store: store, documents: docs))))))));
    await tester.tap(find.text('Abrir')); await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('expense-amount')), '12,34');
    await tapDocumentAction(tester, 'expense-scan');
    expect(docs.scans, 1);
    await revealSave(tester);
    await tester.tap(find.byKey(const Key('expense-save'))); await tester.pump();
    expect(tester.widget<FilledButton>(find.byKey(const Key('expense-save'))).onPressed, isNull);
    expect(find.byKey(const Key('expense-editor')), findsOneWidget); expect(writes, 1);
    gate.complete(); await tester.pumpAndSettle();
    expect(store.expenses, isEmpty); expect(docs.deleted, isEmpty);
    expect(find.byKey(const Key('expense-editor')), findsOneWidget);
    await revealSave(tester);
    await tester.tap(find.byKey(const Key('expense-save'))); await tester.pumpAndSettle();
    expect(store.expenses.single.minor, 1234);
    expect(store.expenses.single.receipt!.fileId, docs.next!.fileId);
    expect(docs.deleted, isEmpty); expect(writes, 2); expect(docs.verifies, 2);
    expect(find.text('Abrir'), findsOneWidget); expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox()); await tester.pumpAndSettle();
  });
  testWidgets('cancelling acquisition preserves draft; abandoning form removes only the new receipt', (tester) async {
    final store = WorkspaceStore(memoryOnly: true); addTearDown(store.dispose);
    final docs = Documents()..next = ExpenseReceipt(fileId: 'receipt-12345678-1234-1234-1234-123456789abc.pdf',
      name: 'Factura.pdf', bytes: 200, pages: 1, sha256: List.filled(64, 'a').join());
    await tester.pumpWidget(app(ExpenseEditor(store: store, documents: docs))); await tester.pumpAndSettle();
    await tapDocumentAction(tester, 'expense-scan');
    expect(docs.scans, 1);
    final id = docs.next!.fileId; docs.next = null;
    await tapDocumentAction(tester, 'expense-import');
    expect(docs.scans, 2);
    expect(find.text('Factura.pdf'), findsOneWidget); expect(docs.deleted, isEmpty);
    await tester.pumpWidget(const SizedBox()); await tester.pumpAndSettle();
    expect(docs.deleted, [id]); expect(store.expenses, isEmpty); expect(tester.takeException(), isNull);
  });
}
