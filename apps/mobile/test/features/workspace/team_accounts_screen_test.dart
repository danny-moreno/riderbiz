import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_scenario.dart';
import 'package:riderbiz_mobile/features/workspace/accounts_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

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
        testWidgets('team row opens a named isolated account with period and reports width=$width dark=$dark scale=$scale', (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 850));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final store = WorkspaceStore(memoryOnly: true, isSimulation: true)
            ..name = 'Administrador'
            ..setup = SimulationScenario.configuration(DateTime(2026, 11, 11, 16));
          addTearDown(store.dispose);
          final before = jsonEncode(store.setup);
          var additions = 0;
          await tester.pumpWidget(MaterialApp(
            theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
            builder: (context, child) => MediaQuery(data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true), child: child!),
            home: AccountsScreen(store: store, employee: false, initialDate: DateTime(2026, 11, 11),
              onAddExpense: () => additions++, onReports: (_) {}, onHistory: () {})));
          await tester.pumpAndSettle();
          final parentList = find.descendant(of: find.byKey(const Key('accounts-list')), matching: find.byType(Scrollable)).first;
          await tester.tap(find.byKey(const ValueKey('accounts-period-day')));
          await tester.pumpAndSettle();
          final row = find.byKey(const ValueKey('team-income-SIM-PAT'));
          await tester.scrollUntilVisible(row, 250, scrollable: parentList);
          await tester.pumpAndSettle();
          expect(find.descendant(of: row, matching: find.text('2,20 €')), findsOneWidget);
          await tester.tap(row); await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('team-account-SIM-PAT')), findsOneWidget);
          expect(tester.widget<Text>(find.byKey(const Key('team-account-name'))).data, 'Pat · trabajador de prueba');
          expect(tester.widget<Text>(find.byKey(const Key('accounts-period-label'))).data, '11 nov 2026');
          final list = find.descendant(of: find.byKey(const Key('accounts-list')), matching: find.byType(Scrollable)).first;
          await tester.scrollUntilVisible(find.byKey(const Key('accounts-result')), 200, scrollable: list);
          await tester.pumpAndSettle();
          expect(tester.widget<Text>(find.byKey(const Key('accounts-result'))).data, '1,90 €');
          expect(find.text('Añadir gasto'), findsNothing);
          expect(find.text('Ingresos por equipo'), findsNothing);
          final expenses = find.byKey(const Key('accounts-add-expense'));
          await tester.scrollUntilVisible(expenses, 250, scrollable: list);
          await tester.pumpAndSettle(); await tester.tap(expenses); await tester.pumpAndSettle();
          expect(find.text('Gasto ficticio de Pat'), findsOneWidget);
          await tester.tap(find.byTooltip('Cerrar gastos')); await tester.pumpAndSettle();
          final reports = find.byKey(const Key('accounts-reports'));
          await tester.tap(find.byTooltip('Más'));
          await tester.pumpAndSettle(); await tester.tap(reports); await tester.pumpAndSettle();
          expect(find.text('Jornadas de Pat · trabajador de prueba'), findsOneWidget);
          final closure = find.byKey(ValueKey('closed-workday-SIM-PAT-${DateTime(2026, 11, 11, 12).toIso8601String()}'));
          await tester.tap(closure); await tester.pumpAndSettle();
          expect(find.byKey(const Key('workday-closed-summary')), findsOneWidget);
          expect(find.textContaining('Pat · trabajador de prueba'), findsOneWidget);
          expect(additions, 0); expect(jsonEncode(store.setup), before);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox()); await tester.pumpAndSettle();
        });
      }
    }
  }
  testWidgets('linked worker without a received summary shows pending rather than administrator totals', (tester) async {
    final store = WorkspaceStore(memoryOnly: true, isSimulation: true)
      ..name = 'Administrador'
      ..setup = {'role': 'owner', 'simulationWorkers': [{'id': 'WAITING', 'name': 'Sam'}]};
    addTearDown(store.dispose);
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(), home: AccountsScreen(
      store: store, employee: false, onAddExpense: () {}, onReports: (_) {}, onHistory: () {})));
    await tester.pumpAndSettle();
    final list = find.descendant(of: find.byKey(const Key('accounts-list')), matching: find.byType(Scrollable)).first;
    final row = find.byKey(const ValueKey('team-income-WAITING'));
    await tester.scrollUntilVisible(row, 250, scrollable: list); await tester.pumpAndSettle();
    expect(find.descendant(of: row, matching: find.text('Pendiente')), findsOneWidget);
    await tester.tap(row); await tester.pumpAndSettle();
    expect(find.text('Sam'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('accounts-result'))).data, '—');
    expect(tester.widget<FilledButton>(find.byKey(const Key('accounts-add-expense'))).onPressed, isNull);
    expect(tester.takeException(), isNull);
  });
}
