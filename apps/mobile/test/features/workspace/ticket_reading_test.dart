import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/expense_documents.dart';
import 'package:riderbiz_mobile/features/workspace/expense_editor.dart';
import 'package:riderbiz_mobile/features/workspace/expense_receipt.dart';
import 'package:riderbiz_mobile/features/workspace/ticket_reading.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

/// Danny, 05-12-2026: the scanned ticket fills amount, IVA, date and fuel.
/// Fictitious tickets only; no real business or person data.

final _now = DateTime(2026, 12, 5, 20);

class _Documents extends ExpenseDocuments {
  _Documents(this.reading);
  final TicketReading reading;
  @override bool get available => true;
  @override Future<ExpenseReceipt?> acquire({required bool scan}) async => const ExpenseReceipt(
    fileId: 'receipt-00000000-0000-0000-0000-000000000000.pdf', name: 'Ticket.pdf',
    bytes: 2048, pages: 1, sha256: '0000000000000000000000000000000000000000000000000000000000000000');
  @override Future<TicketReading> readTicket(ExpenseReceipt receipt) async => reading;
  @override Future<void> verify(ExpenseReceipt receipt) async {}
  @override Future<void> discard(ExpenseReceipt receipt) async {}
}

Widget _app(Widget child, {bool dark = false}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
  builder: (context, child) => RepaintBoundary(key: const Key('review'), child: MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!)),
  home: child,
);

Future<void> _shot(WidgetTester tester, String name) async {
  const folder = String.fromEnvironment('VAT_REVIEW_DIR');
  if (folder.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('review')));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(folder).create(recursive: true);
    await File('$folder/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Poppins');
    for (final name in ['Regular', 'SemiBold', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Poppins-$name.ttf'));
    }
    await fonts.load();
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  group('parse', () {
    test('fuel ticket: total, single rate, date and fuel', () {
      final r = TicketReading.parse([
        'ESTACION DE SERVICIO FICTICIA', 'CIF B00000000', '03/12/2026 08:14',
        'GASOLEO A  32,51 L  1,495', 'BASE IMPONIBLE 40,17', 'IVA 21% 8,43',
        'TOTAL 48,60', 'TARJETA 48,60',
      ], now: _now);
      expect(r.totalMinor, 4860);
      expect(r.vatRate, 21);
      expect(r.date, DateTime(2026, 12, 3));
      expect(r.fuel, isTrue);
    });
    test('total printed on the next line and thousand separator', () {
      final r = TicketReading.parse(['TALLER FICTICIO', 'IMPORTE TOTAL', '1.210,00 EUR', 'IVA 21,00 %'], now: _now);
      expect(r.totalMinor, 121000);
      expect(r.vatRate, 21);
    });
    test('subtotal, base and IVA lines are never the total', () {
      final r = TicketReading.parse(['SUBTOTAL 90,00', 'BASE 90,00', 'TOTAL IVA 18,90', 'TOTAL A PAGAR 108,90'], now: _now);
      expect(r.totalMinor, 10890);
    });
    test('several rates: no rate is proposed', () {
      final r = TicketReading.parse(['IVA 10% 1,00', 'IVA 21% 2,10', 'TOTAL 23,10'], now: _now);
      expect(r.vatRate, isNull);
      expect(r.totalMinor, 2310);
    });
    test('future or very old dates are ignored; nothing found is empty', () {
      expect(TicketReading.parse(['01/01/2030', 'TOTAL 5,00'], now: _now).date, isNull);
      expect(TicketReading.parse(['01/01/2015'], now: _now).date, isNull);
      expect(TicketReading.parse(['GRACIAS POR SU VISITA'], now: _now).isEmpty, isTrue);
    });
    test('supermarket ticket: «Otros gastos», never fuel for water or milk', () {
      final r = TicketReading.parse([
        'SUPERMERCADO FICTICIO', '04/12/2026 19:02', 'AGUA MINERAL 1,5 LT 0,65', 'LECHE 1 L 0,99',
        'PAN 1,20', 'IVA 4% 0,09', 'IVA 10% 0,15', 'TOTAL 2,84',
      ], now: _now);
      expect(r.fuel, isFalse);
      expect(r.category, 'Otros gastos');
      expect(r.vatRate, isNull);
      expect(r.totalMinor, 284);
    });
    test('workshop ticket: «Reparaciones»; fuel ticket: «Combustible»; empty: none', () {
      expect(TicketReading.parse(['TALLER FICTICIO', 'MANO DE OBRA 20,00', 'TOTAL 24,20'], now: _now).category, 'Reparaciones');
      expect(TicketReading.parse(['GASOLEO A', 'TOTAL 30,00'], now: _now).category, 'Combustible');
      expect(TicketReading.parse(['GRACIAS POR SU VISITA'], now: _now).category, isNull);
    });
  });

  for (final dark in [false, true]) {
    final mode = dark ? 'oscuro' : 'claro';
    testWidgets('scan first: amount, IVA, date and category filled, dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = WorkspaceStore(memoryOnly: true)..name = 'Persona de prueba';
      addTearDown(store.dispose);
      final yesterday = DateUtils.dateOnly(DateTime.now()).subtract(const Duration(days: 1));
      await tester.pumpWidget(_app(ExpenseEditor(store: store, documents: _Documents(
        TicketReading(totalMinor: 4860, vatRate: 21, date: yesterday, fuel: true))), dark: dark));
      await tester.pumpAndSettle();
      await _shot(tester, 'ticket_antes_$mode');
      await tester.tap(find.byKey(const Key('expense-scan-top')));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byKey(const Key('expense-amount'))).controller!.text, '48,60');
      expect(find.byKey(const Key('expense-ticket-read')), findsOneWidget);
      expect(find.textContaining('Leído del ticket: importe, IVA, fecha, categoría'), findsOneWidget);
      await _shot(tester, 'ticket_leido_$mode');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -420));
      await tester.pumpAndSettle();
      await _shot(tester, 'ticket_leido_abajo_$mode');
    });
  }

  testWidgets('supermarket ticket selects «Otros gastos» and leaves the IVA to the rider', (tester) async {
    final store = WorkspaceStore(memoryOnly: true)..name = 'Persona de prueba';
    addTearDown(store.dispose);
    await tester.pumpWidget(_app(ExpenseEditor(store: store, documents: _Documents(TicketReading.parse(
      ['SUPERMERCADO FICTICIO', 'IVA 4% 0,09', 'IVA 10% 0,15', 'TOTAL 2,84'])))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expense-scan-top')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const Key('expense-amount'))).controller!.text, '2,84');
    final other = find.ancestor(of: find.byKey(const ValueKey('expense-category-Otros gastos')), matching: find.byType(Semantics)).first;
    expect(tester.widget<Semantics>(other).properties.selected, isTrue);
    expect(find.textContaining('Leído del ticket: importe, categoría'), findsOneWidget);
  });

  testWidgets('unreadable ticket: says so and never invents an amount', (tester) async {
    final store = WorkspaceStore(memoryOnly: true)..name = 'Persona de prueba';
    addTearDown(store.dispose);
    await tester.pumpWidget(_app(ExpenseEditor(store: store, documents: _Documents(const TicketReading()))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expense-scan-top')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const Key('expense-amount'))).controller!.text, isEmpty);
    expect(find.text('No he podido leer el ticket. Escribe el importe.'), findsOneWidget);
  });
}
