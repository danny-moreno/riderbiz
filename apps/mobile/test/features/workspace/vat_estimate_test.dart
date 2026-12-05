import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/operator_settings/add_operator_screen.dart';
import 'package:riderbiz_mobile/features/operator_settings/add_operator_service.dart';
import 'package:riderbiz_mobile/features/operator_settings/operator_rates_screen.dart';
import 'package:riderbiz_mobile/features/operator_settings/operator_tariff_service.dart';
import 'package:riderbiz_mobile/features/workspace/expense_documents.dart';
import 'package:riderbiz_mobile/features/workspace/expense_editor.dart';
import 'package:riderbiz_mobile/features/workspace/expense_receipt.dart';
import 'package:riderbiz_mobile/features/workspace/ticket_reading.dart';
import 'package:riderbiz_mobile/features/workspace/vat_estimate.dart';
import 'package:riderbiz_mobile/features/workspace/workday_summary.dart';
import 'package:riderbiz_mobile/features/workspace/workday_summary_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

/// Danny, 05-12-2026: «Tus precios son: Sin IVA · Con IVA», the IVA of each
/// ticket and the result without IVA. Estimates; RiderBiz files nothing.

class _Documents extends ExpenseDocuments {
  @override bool get available => true;
  @override Future<ExpenseReceipt?> acquire({required bool scan}) async => const ExpenseReceipt(
    fileId: 'receipt-00000000-0000-0000-0000-000000000000.pdf', name: 'Ticket.pdf',
    bytes: 2048, pages: 1, sha256: '0000000000000000000000000000000000000000000000000000000000000000');
  @override Future<TicketReading> readTicket(ExpenseReceipt receipt) async =>
      const TicketReading(totalMinor: 4860, vatRate: 21, fuel: true);
  @override Future<void> verify(ExpenseReceipt receipt) async {}
  @override Future<void> discard(ExpenseReceipt receipt) async {}
}

Map<String, dynamic> _job(int id, int price, {bool included = false, String kind = 'delivery'}) => {
  'id': id, 'kind': kind, 'status': kind == 'pickup' ? 'collected' : 'delivered',
  'carrierId': 'C', 'carrierName': 'NACEX', 'tariffId': 'T', 'tariffVersionSnapshot': 1,
  'unitPriceMinorSnapshot': price, 'currencySnapshot': 'EUR', 'vatIncludedSnapshot': included,
};

Map<String, dynamic> _close({int? rate = 21}) => WorkdaySummary.build(
  id: 'D', worker: 'Persona de prueba', simulation: true, role: 'owner',
  at: DateTime(2026, 12, 5, 18), vat: (rate: rate),
  jobs: [
    for (var i = 0; i < 40; i++) _job(i, 250),          // 100,00 sin IVA
    for (var i = 40; i < 50; i++) _job(i, 242, included: true), // 24,20 con IVA
  ],
  expenses: [
    WorkExpense(id: 'G1', minor: 1210, category: 'Combustible', date: DateTime(2026, 12, 5), vatRate: 21),
    WorkExpense(id: 'G2', minor: 640, category: 'Otros gastos', date: DateTime(2026, 12, 5)),
  ],
);

Widget _app(Widget child, {bool dark = false}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
  builder: (context, child) => RepaintBoundary(key: const Key('review'), child: MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!)),
  home: Builder(builder: (context) => Scaffold(body: Center(child: TextButton(
    onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => child)),
    child: const Text('Abrir'))))),
);

Future<void> _open(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(app);
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}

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

  test('base and IVA of an amount, with and without IVA included', () {
    expect(VatEstimate.base(121, included: true, rate: 21), 100);
    expect(VatEstimate.vat(121, included: true, rate: 21), 21);
    expect(VatEstimate.base(100, included: false, rate: 21), 100);
    expect(VatEstimate.vat(100, included: false, rate: 21), 21);
    // Where IVA does not apply, nothing is estimated.
    expect(VatEstimate.base(121, included: true, rate: null), 121);
    expect(VatEstimate.vat(121, included: true, rate: null), 0);
  });

  test('territory by the postcodes of the work areas', () {
    expect(VatEstimate.rateForAreas(null), 21);
    expect(VatEstimate.rateForAreas([{'cps': ['31001', '31015']}]), 21);
    expect(VatEstimate.rateForAreas([{'cps': ['35001', '35010', '31001']}]), isNull); // Las Palmas
    expect(VatEstimate.rateForAreas([{'cps': ['38001']}]), isNull); // Tenerife
    expect(VatEstimate.rateForAreas([{'cps': ['51001']}, {'cps': ['52001']}]), isNull);
  });

  test('the close shows income and expenses without IVA, and their IVA', () {
    final vat = _close()['vat'] as Map;
    expect(vat['incomeBase'], 10000 + 2000);
    expect(vat['incomeVat'], 2100 + 420);
    expect(vat['expenseBase'], 1000 + 640); // unknown IVA counts whole
    expect(vat['expenseVat'], 210);
    expect(vat['expensesUnknown'], 1);
    expect(vat['resultBase'], 12000 - 1640);
    final csv = WorkdaySummary.csv(_close(), employee: false);
    expect(csv, contains('"Resultado sin IVA";"103.60";"EUR"'));
    // Canarias, Ceuta y Melilla: no estimate.
    final outside = _close(rate: null)['vat'] as Map;
    expect(outside['incomeBase'], 10000 + 2420);
    expect(outside['incomeVat'], 0);
    expect(outside['expensesUnknown'], 0);
    // Closes made before keep no estimate.
    final old = WorkdaySummary.build(id: 'O', worker: 'R', simulation: true, role: 'owner',
        at: DateTime(2026, 12, 4), jobs: [_job(1, 250)], expenses: const []);
    expect(old.containsKey('vat'), isFalse);
  });

  test('a later tariff keeps its IVA choice on the service', () {
    final closure = WorkdaySummary.build(id: 'L', worker: 'R', simulation: false, role: 'owner',
        at: DateTime(2026, 12, 5), vat: (rate: 21),
        jobs: [{'id': 1, 'kind': 'delivery', 'status': 'delivered', 'carrierId': 'C'}], expenses: const []);
    final priced = WorkdaySummary.withLaterTariffs(closure,
        {'C': (id: 'T', version: 1, delivery: 121, pickup: null, currency: 'EUR', vatIncluded: true)},
        DateTime(2026, 12, 6))!;
    expect((priced['vat'] as Map)['incomeBase'], 100);
    expect((priced['jobs'] as List).single['vatIncludedSnapshot'], isTrue);
  });

  for (final dark in [false, true]) {
    final mode = dark ? 'oscuro' : 'claro';
    testWidgets('add operator: list, «Definitivo» and «Con IVA» saved, dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final store = WorkspaceStore(memoryOnly: true);
      addTearDown(store.dispose);
      await _open(tester, _app(AddOperatorScreen(database: database, askArea: false, store: store), dark: dark));
      await tester.enterText(find.byKey(const Key('new-operator-name')), 'na');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('operator-suggestions')), findsOneWidget);
      expect(find.text('¿No está en la lista? Escríbelo entero y guárdalo igual.'), findsOneWidget);
      await _shot(tester, 'alta_lista_$mode');
      await tester.tap(find.byKey(const Key('operator-suggestion-NACEX')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('operator-suggestions')), findsNothing);
      final permanent = tester.widget<ChoiceChip>(find.byKey(const ValueKey('operator-duration-permanent')));
      expect(permanent.selected, isTrue);
      // Prices are never filled in by RiderBiz.
      expect(tester.widget<TextField>(find.descendant(of: find.byKey(const Key('new-operator-delivery')),
          matching: find.byType(TextField))).controller!.text, isEmpty);
      expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('prices-vat-excluded'))).selected, isTrue);
      await tester.tap(find.byKey(const ValueKey('prices-vat-included')));
      await tester.enterText(find.byKey(const Key('new-operator-delivery')), '1,50');
      await tester.enterText(find.byKey(const Key('new-operator-pickup')), '1');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await _shot(tester, 'alta_nacex_$mode');
      final save = find.byKey(const Key('new-operator-save'));
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      final tariff = (await tester.runAsync(() => database.select(database.operatorTariffs).get()))!.single;
      expect(tariff.pricesIncludeVat, isTrue);
      expect(tariff.unitPriceMinor, 150);
      expect(tariff.validUntil, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('expense: IVA of the ticket, dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = WorkspaceStore(memoryOnly: true);
      addTearDown(store.dispose);
      await _open(tester, _app(ExpenseEditor(store: store, documents: _Documents()), dark: dark));
      await tester.enterText(find.byKey(const Key('expense-amount')), '48,60');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      expect(find.text('IVA 21 % · 8,43 € · Sin IVA 40,17 €'), findsOneWidget);
      // Legal retention shown with the ticket (Danny, 05-12-2026).
      final scan = find.byKey(const Key('expense-scan'));
      await tester.ensureVisible(scan);
      await tester.pumpAndSettle();
      await tester.tap(scan);
      await tester.pumpAndSettle();
      final today = DateTime.now();
      expect(find.textContaining('guárdalo hasta el 31/12/${today.year + 6}'), findsOneWidget);
      expect(find.text('La foto NO sustituye al ticket original'), findsOneWidget);
      expect(find.textContaining('RiderBiz no se hace responsable'), findsOneWidget);
      expect(find.text('Añade solo gastos deducibles: factura o ticket con tu NIF.'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('expense-receipt-retention')));
      await tester.pumpAndSettle();
      await _shot(tester, 'gasto_conservacion_$mode');
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 2000));
      await tester.pumpAndSettle();
      await _shot(tester, 'gasto_iva_$mode');
      await tester.tap(find.byKey(const ValueKey('expense-vat-unknown')));
      await tester.pumpAndSettle();
      expect(find.text('Sin IVA indicado: cuenta el importe entero.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('expense-vat-10')));
      await tester.pumpAndSettle();
      final save = find.byKey(const Key('expense-save'));
      await tester.scrollUntilVisible(save, 300, scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(store.expenses.single.vatRate, 10);
      expect(WorkExpense.fromJson(store.expenses.single.toJson()).vatRate, 10);
    });

    testWidgets('edit tariffs: «Sin IVA · Con IVA» side by side, dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await tester.runAsync(() => OperatorTariffService(database).createInitialConfiguration(
        operatorId: 'OP-1', operatorName: 'CTT Express', tariffId: 'RATE-1',
        unitPriceMinor: 120, pickupUnitPriceMinor: 90, currency: 'EUR', validFrom: DateTime.utc(2026, 12, 1)));
      await _open(tester, _app(OperatorRatesScreen(database: database), dark: dark));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CTT Express'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      final included = tester.getCenter(find.byKey(const ValueKey('prices-vat-included')));
      final excluded = tester.getCenter(find.byKey(const ValueKey('prices-vat-excluded')));
      expect(included.dy, excluded.dy); // same line
      await _shot(tester, 'editar_tarifas_$mode');
    });

    testWidgets('operators: usual on top, one-off below, compact actions and delete, dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final now = DateTime.now();
      final service = AddOperatorService(database);
      await tester.runAsync(() async {
        for (final (i, name, duration, at) in [
          (1, 'GLS', OperatorDuration.permanent, now),
          (2, 'CTT Express', OperatorDuration.permanent, now),
          (3, 'NACEX', OperatorDuration.days, now),
          (4, 'SEUR', OperatorDuration.days, now.subtract(const Duration(days: 5))),
        ]) {
          await service.save(AddOperatorRequest(id: 'R$i', name: name, deliveryMinor: 120 + i * 10,
            pickupMinor: 90, at: at, duration: duration, days: 2, pricesIncludeVat: i == 3));
        }
      });
      await _open(tester, _app(OperatorRatesScreen(database: database), dark: dark));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(find.text('Habituales'), findsOneWidget);
      expect(find.text('Colaboraciones puntuales'), findsOneWidget);
      // Usual above one-off.
      expect(tester.getTopLeft(find.text('GLS')).dy, lessThan(tester.getTopLeft(find.text('NACEX')).dy));
      expect(find.textContaining('Activo hasta el'), findsOneWidget);
      expect(find.textContaining('Terminado el'), findsOneWidget);
      await _shot(tester, 'operadores_lista_$mode');
      // Delete keeps the tariff rows for the records.
      final operators = await tester.runAsync(() => database.select(database.logisticsOperators).get());
      final gls = operators!.firstWhere((o) => o.name == 'GLS');
      await tester.tap(find.byKey(ValueKey('operator-delete-${gls.id}')));
      await tester.pumpAndSettle();
      expect(find.text('¿Eliminar GLS?'), findsOneWidget);
      await _shot(tester, 'operadores_eliminar_$mode');
      await tester.tap(find.byKey(const Key('operator-delete-confirm')));
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
      expect(find.text('No se pudo eliminar. No se ha cambiado nada.'), findsNothing);
      expect(find.text('GLS'), findsNothing);
      final tariffs = await tester.runAsync(() => database.select(database.operatorTariffs).get());
      expect(tariffs!.length, 4);
      // Added again later, it comes back with a new tariff.
      await tester.runAsync(() => service.save(AddOperatorRequest(id: 'R5', name: 'GLS', deliveryMinor: 150,
        pickupMinor: 90, at: DateTime.now().add(const Duration(seconds: 1)), duration: OperatorDuration.permanent, days: 1)));
      final back = await tester.runAsync(() => (database.select(database.logisticsOperators)
        ..where((o) => o.id.equals(gls.id))).getSingle());
      expect(back!.isActive, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('workday report: result without IVA and the IVA lines, dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await _open(tester, _app(WorkdaySummaryScreen(summary: _close(), employee: false), dark: dark));
      expect(find.text('Sin IVA · ingresos menos gastos · EUR'), findsOneWidget);
      expect(find.text('Ingresos sin IVA'), findsOneWidget);
      expect(find.text('Gastos sin IVA'), findsOneWidget);
      expect(find.text('IVA de tus ingresos (21 %)'), findsOneWidget);
      expect(find.byKey(const Key('vat-unknown-expenses')), findsOneWidget);
      await _shot(tester, 'cierre_iva_$mode');
      await tester.pumpWidget(const SizedBox());
      await _open(tester, _app(WorkdaySummaryScreen(summary: _close(rate: null), employee: false), dark: dark));
      expect(find.byKey(const Key('vat-not-applicable')), findsOneWidget);
      expect(find.text('Antes de impuestos · EUR'), findsOneWidget);
    });
  }
}
