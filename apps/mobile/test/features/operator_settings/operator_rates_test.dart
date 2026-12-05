import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/operator_settings/operator_rates_screen.dart';
import 'package:riderbiz_mobile/features/operator_settings/operator_tariff_service.dart';

void main() {
  test('rates use exact cents and reject ambiguous or invalid input', () {
    expect(parseRateMinor('1,25'), 125);
    expect(parseRateMinor('2.5'), 250);
    expect(parseRateMinor('0'), 0);
    expect(parseRateMinor(' 9,99 '), 999);
    for (final input in ['-1', '1,001', 'NaN', '1,2.3', '', '1e2', '1 000']) {
      expect(parseRateMinor(input), isNull, reason: input);
    }
  });
  test(
    'independent pickup prices preserve historical tariff versions',
    () async {
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final service = OperatorTariffService(db);
      final t = DateTime.utc(2026, 11, 1);
      await service.createInitialConfiguration(
        operatorId: 'dhl',
        operatorName: 'DHL',
        tariffId: 't1',
        unitPriceMinor: 125,
        pickupUnitPriceMinor: 210,
        currency: 'EUR',
        validFrom: t,
      );
      final next = await service.createTariffVersion(
        operatorId: 'dhl',
        tariffId: 't2',
        unitPriceMinor: 150,
        pickupUnitPriceMinor: 275,
        currency: 'EUR',
        validFrom: t.add(const Duration(days: 1)),
      );
      expect(next.pickupUnitPriceMinor, 275);
      final old = (await service.activeTariffsForOperator(
        operatorId: 'dhl',
        at: t,
      )).single;
      expect(old.unitPriceMinor, 125);
      expect(old.pickupUnitPriceMinor, 210);
      final preserved = await service.createTariffVersion(
        operatorId: 'dhl',
        tariffId: 't3',
        unitPriceMinor: 160,
        currency: 'EUR',
        validFrom: t.add(const Duration(days: 2)),
      );
      expect(preserved.pickupUnitPriceMinor, 275);
      final cleared = await service.createTariffVersion(
        operatorId: 'dhl',
        tariffId: 't4',
        unitPriceMinor: 170,
        currency: 'EUR',
        clearPickupPrice: true,
        validFrom: t.add(const Duration(days: 3)),
      );
      expect(cleared.pickupUnitPriceMinor, isNull);
    },
  );
  test('negative pickup rejected atomically; zero explicit allowed; unknown stays null', () async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final service = OperatorTariffService(db);
    Future<void> create(String id, int? pickup) =>
        service.createInitialConfiguration(
          operatorId: id,
          operatorName: id,
          tariffId: 't-$id',
          unitPriceMinor: 100,
          pickupUnitPriceMinor: pickup,
          currency: 'EUR',
          validFrom: DateTime.utc(2026),
        );
    await expectLater(create('negative', -1), throwsArgumentError);
    expect(await db.select(db.logisticsOperators).get(), isEmpty);
    await create('zero', 0);
    await create('unknown', null);
    final rows = await db.select(db.operatorTariffs).get();
    expect(rows.first.pickupUnitPriceMinor, 0);
    expect(rows.last.pickupUnitPriceMinor, isNull);
    await expectLater(
      db.customStatement(
        'UPDATE operator_tariffs SET pickup_unit_price_minor = -1',
      ),
      throwsA(anything),
    );
  });
  testWidgets('operator editor saves delivery and pickup independently', (
    tester,
  ) async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      MaterialApp(home: OperatorRatesScreen(database: db)),
    );
    await tester.pumpAndSettle();
    // «Agregar operador» opens the approved setup, with the carriers list.
    await tester.tap(find.text('Agregar operador'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('new-operator-name')), 'ctt');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('operator-suggestions')), findsOneWidget);
    await tester.tap(find.byKey(const Key('operator-suggestion-CTT Express')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('new-operator-delivery')), '1,25');
    await tester.enterText(find.byKey(const Key('new-operator-pickup')), '2,75');
    final save = find.byKey(const Key('new-operator-save'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pump(const Duration(milliseconds: 300));
    final rate = await tester.runAsync(() => db.select(db.operatorTariffs).getSingle());
    expect(rate!.unitPriceMinor, 125);
    expect(rate.pickupUnitPriceMinor, 275);
    expect(rate.validUntil, isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('an operator with «Tarifa pendiente» can be opened and gets its first tariff', (tester) async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.into(db.logisticsOperators).insert(LogisticsOperatorsCompanion.insert(
        id: 'OP-1', name: 'Correos Express', createdAt: DateTime.utc(2026, 11, 22)));
    await tester.pumpWidget(MaterialApp(home: OperatorRatesScreen(database: db)));
    await tester.pumpAndSettle();
    expect(find.text('Tarifa pendiente'), findsOneWidget);
    await tester.tap(find.text('Correos Express'));
    await tester.pumpAndSettle();
    expect(find.text('Editar tarifas'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Precio por entrega (€)'), '1,50');
    await tester.enterText(find.widgetWithText(TextFormField, 'Precio por recogida (€)'), '0');
    await tester.runAsync(() async {
      await tester.tap(find.text('Guardar'));
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudo guardar'), findsNothing);
    final rates = await tester.runAsync(() => OperatorTariffService(db).activeTariffsForOperator(operatorId: 'OP-1',
        at: DateTime.now().toUtc().add(const Duration(seconds: 1))));
    expect(rates!.single.unitPriceMinor, 150);
    expect(rates.single.version, 1);
  });
}
