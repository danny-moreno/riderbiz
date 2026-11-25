import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/accounts_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

WorkspaceStore fixture({bool employee = false}) {
  Map<String, dynamic> job(int id, int day, int price) => {
    'id': id, 'kind': 'delivery', 'status': 'delivered',
    'completedAt': DateTime(2026, 11, day, 12).toIso8601String(),
    'carrierId': 'A', 'carrierName': 'Operador A', 'tariffId': 'T',
    'tariffVersionSnapshot': 1, 'unitPriceMinorSnapshot': price, 'currencySnapshot': 'EUR',
  };
  return WorkspaceStore(memoryOnly: true)
    ..name = 'Prueba'
    ..setup = {'role': employee ? 'employee' : 'owner', 'workRouteId': 'TEST'}
    ..jobs = [job(1, 11, 200), job(2, 9, 300), job(3, 1, 700)]
    ..expenses = [
      WorkExpense(id: 'E1', minor: 100, category: 'Combustible', note: 'Ticket guardado', date: DateTime(2026, 11, 11)),
      WorkExpense(id: 'E2', minor: 200, category: 'Otros', date: DateTime(2026, 11, 1)),
      if (employee) WorkExpense(id: 'PRIVATE', minor: 9999, category: 'Privado del titular',
        ownerOnly: true, date: DateTime(2026, 11, 11)),
    ];
}

Widget app(Widget screen, {bool dark = false, double scale = 1}) => MaterialApp(
  theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
  builder: (context, child) => MediaQuery(data: MediaQuery.of(context)
    .copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true), child: child!),
  home: screen,
);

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
      for (final scale in [1.0, 2.0]) {
        testWidgets('accounts filter periods and keep actionable layout width=$width dark=$dark scale=$scale', (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 800));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final store = fixture(); addTearDown(store.dispose);
          var expenses = 0, reports = 0, history = 0;
          await tester.pumpWidget(app(AccountsScreen(store: store, employee: false,
            initialDate: DateTime(2026, 11, 11), onAddExpense: () => expenses++,
            onReports: (_) => reports++, onHistory: () => history++), dark: dark, scale: scale));
          await tester.pumpAndSettle();
          final list = find.descendant(of: find.byKey(const Key('accounts-list')),
            matching: find.byType(Scrollable)).first;
          final result = find.byKey(const Key('accounts-result'));
          Future<void> visible(Finder target, [double delta = 250]) async {
            await tester.scrollUntilVisible(target, delta, scrollable: list);
            await tester.pumpAndSettle();
          }
          await visible(result);
          expect(tester.widget<Text>(result).data, '4,00 €');
          if (scale == 1) {
            final income = tester.getRect(find.byKey(const Key('accounts-income')));
            final spending = tester.getRect(find.byKey(const Key('accounts-spending')));
            expect(income.top, closeTo(spending.top, .01));
            expect(income.right, lessThan(spending.left));
          }
          final day = find.byKey(const ValueKey('accounts-period-day'));
          await visible(day, -250); await tester.tap(day); await tester.pumpAndSettle();
          await visible(result); expect(tester.widget<Text>(result).data, '1,00 €');
          final previous = find.byTooltip('Periodo anterior');
          await visible(previous, -250); await tester.tap(previous); await tester.pumpAndSettle();
          await visible(result); expect(tester.widget<Text>(result).data, '0,00 €');
          final next = find.byTooltip('Periodo siguiente');
          await visible(next, -250); await tester.tap(next); await tester.pumpAndSettle();
          final month = find.byKey(const ValueKey('accounts-period-month'));
          await visible(month, -250); await tester.tap(month); await tester.pumpAndSettle();
          await visible(result); expect(tester.widget<Text>(result).data, '9,00 €');
          final add = find.byKey(const Key('accounts-add-expense'));
          await visible(add); expect(tester.getSize(add).height, greaterThanOrEqualTo(48));
          await tester.tap(add); expect(expenses, 1);
          final category = find.byKey(const ValueKey('accounts-category-Combustible'));
          await visible(category); await tester.tap(category); await tester.pumpAndSettle();
          expect(find.text('Ticket guardado'), findsOneWidget);
          await tester.tap(find.byTooltip('Cerrar gastos')); await tester.pumpAndSettle();
          expect(find.text('Ticket guardado'), findsNothing);
          final past = find.byKey(const Key('accounts-history'));
          await tester.tap(find.byTooltip('Más')); await tester.pumpAndSettle();
          await tester.tap(past); await tester.pumpAndSettle(); expect(history, 1);
          final report = find.byKey(const Key('accounts-reports'));
          await tester.tap(find.byTooltip('Más')); await tester.pumpAndSettle();
          await tester.tap(report); await tester.pumpAndSettle(); expect(reports, 1);
          expect(find.text('DATOS DE EJEMPLO'), findsNothing);
          expect(find.text('Cerrada'), findsNothing);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox()); await tester.pumpAndSettle();
        });
      }
    }
  }
  testWidgets('committed expenses refresh the current period without resetting its selector', (tester) async {
    final store = fixture(); addTearDown(store.dispose);
    await tester.pumpWidget(app(AccountsScreen(store: store, employee: false,
      initialDate: DateTime(2026, 11, 11), onAddExpense: () {}, onReports: (_) {}, onHistory: () {})));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('accounts-result'))).data, '4,00 €');
    await store.addExpense(WorkExpense(id: 'NEW', minor: 50, category: 'Otros', date: DateTime(2026, 11, 11)));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('accounts-result'))).data, '3,50 €');
    expect(tester.widget<Text>(find.byKey(const Key('accounts-period-label'))).data, '9–15 nov 2026');
    expect(tester.takeException(), isNull);
  });

  testWidgets('employee accounts never expose business income or owner-only expense details', (tester) async {
    final store = fixture(employee: true); addTearDown(store.dispose);
    await tester.pumpWidget(app(AccountsScreen(store: store, employee: true,
      initialDate: DateTime(2026, 11, 11), onAddExpense: () {}, onReports: (_) {}, onHistory: () {})));
    await tester.pumpAndSettle();
    expect(find.text('Tus gastos de trabajo'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('accounts-result'))).data, '1,00 €');
    expect(find.text('Ingresos por operador'), findsNothing);
    expect(find.text('Resultado registrado'), findsNothing);
    await tester.tap(find.byTooltip('Más'));
    await tester.pumpAndSettle();
    expect(find.text('Privado del titular'), findsNothing);
    expect(find.text('Resumen de trabajo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
