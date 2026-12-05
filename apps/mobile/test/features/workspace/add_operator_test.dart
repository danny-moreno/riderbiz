import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/dashboard/dashboard_screen.dart';
import 'package:riderbiz_mobile/features/onboarding/riderbiz_bubble_frame.dart';
import 'package:riderbiz_mobile/features/operator_settings/add_operator_screen.dart';
import 'package:riderbiz_mobile/features/operator_settings/add_operator_service.dart';
import 'package:riderbiz_mobile/features/operator_settings/operator_tariff_service.dart';
import 'package:riderbiz_mobile/features/operator_settings/operator_rates_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workday_preparation.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

// A scroll marks layout dirty. Render the new position before sending input.
Future<void> revealOperatorControl(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
}

AddOperatorRequest request(String id, DateTime at, {
  String name = 'Operador de prueba',
  OperatorDuration duration = OperatorDuration.today,
  int days = 1,
  int delivery = 120,
  int pickup = 150,
}) => AddOperatorRequest(
  id: id, name: name, at: at, duration: duration, days: days,
  deliveryMinor: delivery, pickupMinor: pickup,
);

void main() {
  test('duration includes today and ends at local midnight across year boundaries', () {
    final now = DateTime(2026, 12, 31, 23, 42);
    expect(operatorAvailabilityEnd(now, OperatorDuration.today),
        DateTime(2027, 1, 1).toUtc());
    expect(operatorAvailabilityEnd(now, OperatorDuration.days, days: 7),
        DateTime(2027, 1, 7).toUtc());
    expect(operatorAvailabilityEnd(now, OperatorDuration.permanent), isNull);
    for (final count in [0, -1, 3651]) {
      expect(() => operatorAvailabilityEnd(now, OperatorDuration.days, days: count),
          throwsArgumentError);
    }
    // Local calendar construction, rather than an assumed 24-hour duration.
    final march = DateTime(2026, 3, 28, 22);
    expect(operatorAvailabilityEnd(march, OperatorDuration.days, days: 3),
        DateTime(2026, 3, 31).toUtc());
  });

  test('both prices persist atomically and a retried save creates one operator', () async {
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final service = AddOperatorService(database);
    final added = request('ONE', DateTime(2026, 11, 14, 8, 0, 0, 125));
    await service.save(added);
    await service.save(added);
    expect(await database.select(database.logisticsOperators).get(), hasLength(1));
    final rates = await database.select(database.operatorTariffs).get();
    expect(rates, hasLength(1));
    expect(rates.single.unitPriceMinor, 120);
    expect(rates.single.pickupUnitPriceMinor, 150);
    final tariffs = OperatorTariffService(database);
    expect(await tariffs.activeTariffsForOperator(
      operatorId: 'OP-ONE', at: DateTime(2026, 11, 14, 23, 59, 59),
    ), hasLength(1));
    expect(await tariffs.activeTariffsForOperator(
      operatorId: 'OP-ONE', at: DateTime(2026, 11, 15),
    ), isEmpty);
    await expectLater(service.save(request('DUP', DateTime(2026, 11, 14, 9),
      name: '  operador   DE prueba  ')), throwsA(isA<OperatorAlreadyConfigured>()));
    expect(await database.select(database.operatorTariffs).get(), hasLength(1));
  });

  test('failed expiration write rolls back operator and tariff together', () async {
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await database.select(database.logisticsOperators).get();
    await database.customStatement(
      "CREATE TRIGGER reject_temporary BEFORE UPDATE OF valid_until ON operator_tariffs "
      "BEGIN SELECT RAISE(ABORT, 'test storage failure'); END",
    );
    await expectLater(AddOperatorService(database).save(
      request('FAIL', DateTime(2026, 11, 14, 8)),
    ), throwsA(anything));
    expect(await database.select(database.logisticsOperators).get(), isEmpty);
    expect(await database.select(database.operatorTariffs).get(), isEmpty);
  });

  test('expired operator is reused without extending or rewriting the old tariff', () async {
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final service = AddOperatorService(database);
    await service.save(request('OLD', DateTime(2026, 11, 14, 8)));
    final old = (await database.select(database.operatorTariffs).get()).single;
    await service.save(request('NEW', DateTime(2026, 11, 18, 8),
      duration: OperatorDuration.days, days: 3, delivery: 200, pickup: 250));
    final rates = await database.select(database.operatorTariffs).get();
    expect(rates, hasLength(2));
    expect(rates.singleWhere((row) => row.id == 'OLD'), old);
    expect(rates.singleWhere((row) => row.id == 'NEW').version, 2);
    final tariffs = OperatorTariffService(database);
    expect(await tariffs.activeTariffsForOperator(
      operatorId: 'OP-OLD', at: DateTime(2026, 11, 16, 12),
    ), isEmpty);
    expect(await tariffs.activeTariffsForOperator(
      operatorId: 'OP-OLD', at: DateTime(2026, 11, 20, 23, 59),
    ), hasLength(1));
    expect(await tariffs.activeTariffsForOperator(
      operatorId: 'OP-OLD', at: DateTime(2026, 11, 21),
    ), isEmpty);
    final estimate = await RouteIncomeEstimate.load(database, [
      {'id': 'D', 'kind': 'delivery', 'status': 'delivered',
        'unitPriceMinorSnapshot': 120, 'currencySnapshot': 'EUR'},
      {'id': 'P', 'kind': 'pickup', 'status': 'collected',
        'unitPriceMinorSnapshot': 150, 'currencySnapshot': 'EUR'},
    ]);
    expect(estimate.total, 270);
  });

  test('permanent rate has no end and invalid prices leave no records', () async {
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final service = AddOperatorService(database);
    for (final (delivery, pickup) in [(0, 150), (120, -1)]) {
      await expectLater(service.save(request('BAD', DateTime(2026, 11, 14),
        delivery: delivery, pickup: pickup)), throwsArgumentError);
    }
    expect(await database.select(database.logisticsOperators).get(), isEmpty);
    await service.save(request('PERM', DateTime(2026, 11, 14),
      duration: OperatorDuration.permanent, pickup: 0));
    expect((await database.select(database.operatorTariffs).get()).single.validUntil, isNull);
    expect(await OperatorTariffService(database).activeTariffsForOperator(
      operatorId: 'OP-PERM', at: DateTime(2030),
    ), hasLength(1));
  });

  for (final dark in [false, true]) {
    testWidgets('only adds the block and keeps navigation and minimize dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final store = WorkspaceStore(memoryOnly: true);
      addTearDown(store.dispose);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(
        navigatorKey: navigator,
        theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
        builder: (context, child) => RiderBizBubbleFrame(navigator: navigator, child: child!),
        home: DashboardScreen(database: database, store: store,
          validationBuilder: (_) => const SizedBox()),
      ));
      await tester.pumpAndSettle();
      final navigation = find.byKey(const Key('dashboard-bottom-navigation'));
      await tester.tap(find.descendant(of: navigation, matching: find.text('Jornada')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('preparation-add-operator')), findsNothing);
      final minimize = find.byKey(const Key('riderbiz-minimize-bubble'));
      final navRect = tester.getRect(navigation);
      final minimizeRect = tester.getRect(minimize);
      await tester.tap(find.byTooltip('Más'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Añadir operador'));
      await tester.pumpAndSettle();
      expect(find.byType(AddOperatorScreen), findsOneWidget);
      expect(tester.getRect(navigation), navRect);
      expect(tester.getRect(minimize), minimizeRect);
      for (final label in ['Inicio', 'Jornada', 'Reparto', 'Equipo']) {
        expect(find.descendant(of: navigation, matching: find.text(label)).hitTestable(), findsOneWidget);
      }
      await revealOperatorControl(tester, find.text('Cancelar'));
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('Preparación de jornada'), findsOneWidget);
      expect(await database.select(database.logisticsOperators).get(), isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('form validates days and cents, scrolls and saves dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await tester.pumpWidget(MaterialApp(
        theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.6)),
          child: child!,
        ),
        home: Builder(builder: (context) => Scaffold(body: TextButton(
          onPressed: () => Navigator.push<bool>(context, MaterialPageRoute(
            builder: (_) => AddOperatorScreen(database: database, askArea: false),
          )),
          child: const Text('Abrir'),
        ))),
      ));
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      final daysChoice = find.byKey(const Key('operator-duration-days'));
      await revealOperatorControl(tester, daysChoice);
      await tester.tap(daysChoice);
      await tester.pumpAndSettle();
      Future<void> fill(String id, String value) async {
        final field = find.byKey(Key(id));
        await revealOperatorControl(tester, field);
        await tester.enterText(field, value);
        tester.testTextInput.hide();
        await tester.pumpAndSettle();
      }
      Future<void> save() async {
        final button = find.byKey(const Key('new-operator-save'));
        await revealOperatorControl(tester, button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }
      await fill('new-operator-name', 'Nuevo operador');
      await fill('new-operator-days', '0');
      await fill('new-operator-delivery', '1,205');
      await fill('new-operator-pickup', '1,50');
      await save();
      expect(await database.select(database.logisticsOperators).get(), isEmpty);
      await fill('new-operator-days', '7');
      await fill('new-operator-delivery', '1,20');
      await save();
      expect(find.text('Abrir'), findsOneWidget);
      final tariff = (await database.select(database.operatorTariffs).get()).single;
      expect(tariff.unitPriceMinor, 120);
      expect(tariff.pickupUnitPriceMinor, 150);
      expect(tariff.validUntil, isNotNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }

  testWidgets('«Operadores y tarifas» opens from a dashboard block and from Preparación de jornada', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final store = WorkspaceStore(memoryOnly: true);
    addTearDown(store.dispose);
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(),
      home: DashboardScreen(database: database, store: store, validationBuilder: (_) => const SizedBox())));
    await tester.pumpAndSettle();
    // A direct block under «A mano, en tu jornada», not in the «Más» menu.
    await tester.tap(find.byTooltip('Más'));
    await tester.pumpAndSettle();
    expect(find.text('Operadores y tarifas'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    final block = find.byKey(const Key('module-operators'));
    await tester.scrollUntilVisible(block, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(block);
    await tester.pumpAndSettle();
    expect(find.byType(OperatorRatesScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    final navigation = find.byKey(const Key('dashboard-bottom-navigation'));
    await tester.tap(find.descendant(of: navigation, matching: find.text('Jornada')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Más'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('preparation-operators')));
    await tester.pumpAndSettle();
    expect(find.byType(OperatorRatesScreen), findsOneWidget);
  });
}
