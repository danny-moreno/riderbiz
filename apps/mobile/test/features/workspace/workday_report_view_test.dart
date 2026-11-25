import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/workday_summary.dart';
import 'package:riderbiz_mobile/features/workspace/workday_summary_screen.dart';
import 'package:riderbiz_mobile/features/workspace/work_expense.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

Map<String, dynamic> _summary(String id, int day) => WorkdaySummary.build(
  id: id, worker: 'Persona de prueba', simulation: true, role: 'owner',
  at: DateTime(2026, 11, day, 18),
  jobs: [
    for (final entry in [(1, 'delivery', 'delivered', 'EUR', 200),
        (2, 'pickup', 'collected', 'EUR', 150), (3, 'delivery', 'delivered', 'USD', 500)])
      {'id': entry.$1, 'kind': entry.$2, 'status': entry.$3, 'carrierId': 'C',
        'carrierName': 'Operador de prueba', 'tariffId': 'T', 'tariffVersionSnapshot': 1,
        'unitPriceMinorSnapshot': entry.$5, 'currencySnapshot': entry.$4},
    {'id': 4, 'kind': 'delivery', 'status': 'delivered'},
    {'id': 5, 'kind': 'delivery', 'status': 'absent', 'resolved': true, 'returnedToOperator': true},
    {'id': 6, 'kind': 'pickup', 'status': 'not_collected', 'resolved': true},
  ],
  expenses: [
    WorkExpense(id: 'E1', minor: 100, category: 'Combustible', date: DateTime(2026, 11, day)),
    WorkExpense(id: 'E2', minor: 200, category: 'Gasto privado del titular',
      date: DateTime(2026, 11, day), ownerOnly: true),
  ],
);

Widget _app(Widget child, {bool dark = false, double scale = 1}) => MaterialApp(
  theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
  builder: (context, child) => MediaQuery(data: MediaQuery.of(context)
    .copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true), child: child!),
  home: child,
);

void main() {
  setUpAll(() async {
    final loader = FontLoader('Poppins');
    for (final name in ['Poppins-Regular.ttf', 'Poppins-SemiBold.ttf', 'Poppins-Bold.ttf']) {
      loader.addFont(rootBundle.load('assets/fonts/$name'));
    }
    await loader.load();
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
    .setMockMethodCallHandler(SystemChannels.platform, null));

  for (final width in [320.0, 390.0]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('report follows two-column design with scrolling CSV and read-only history width=$width dark=$dark scale=$scale',
          (tester) async {
            await tester.binding.setSurfaceSize(Size(width, 700));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final current = _summary('CURRENT', 11), old = _summary('OLDER', 10);
            final before = jsonEncode([current, old]);
            String? copied;
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, (call) async {
                if (call.method == 'Clipboard.setData') {
                  copied = (call.arguments as Map)['text'] as String;
                }
                return null;
              });
            await tester.pumpWidget(_app(WorkdaySummaryScreen(summary: current,
              employee: false, history: [current, old]), dark: dark, scale: scale));
            await tester.pumpAndSettle();
            expect(tester.widget<Text>(find.byKey(const Key('report-result'))).data, '0,50 €');
            expect(tester.widget<Text>(find.byKey(const ValueKey('report-income-USD'))).data, '5,00 USD');
            expect(find.text('Nueva jornada'), findsNothing);
            final csv = find.byKey(const Key('copy-workday-csv'));
            final report = tester.widget<Scaffold>(find.byKey(const Key('workday-closed-summary')));
            expect(report.bottomNavigationBar, isNull);
            if (scale == 1) {
              final income = tester.getRect(find.byKey(const Key('report-income')));
              final spending = tester.getRect(find.byKey(const Key('report-expenses')));
              expect(income.top, closeTo(spending.top, .01));
              expect(income.right, lessThan(spending.left));
            }
            final list = find.descendant(of: find.byKey(const Key('workday-report-list')),
              matching: find.byType(Scrollable)).first;
            final warning = find.byKey(const Key('report-unpriced'));
            await tester.scrollUntilVisible(warning, 250, scrollable: list);
            await tester.pumpAndSettle();
            expect(find.text('1 servicio sin tarifa'), findsOneWidget);
            final history = find.byKey(const Key('previous-workdays'));
            await tester.scrollUntilVisible(history, 250, scrollable: list);
            await tester.pumpAndSettle();
            await tester.scrollUntilVisible(csv, 250, scrollable: list);
            await tester.pumpAndSettle();
            expect(find.ancestor(of: csv, matching: find.byKey(const Key('workday-report-list'))), findsOneWidget);
            expect(csv.hitTestable(), findsOneWidget);
            expect(tester.getSize(csv).height, greaterThanOrEqualTo(48));
            expect(tester.getRect(history).bottom, lessThan(tester.getRect(csv).top));
            await tester.tap(csv);
            await tester.pumpAndSettle();
            expect(copied, WorkdaySummary.csv(current, employee: false));
            ScaffoldMessenger.of(tester.element(csv)).removeCurrentSnackBar();
            await tester.pumpAndSettle();
            await tester.scrollUntilVisible(find.byKey(const Key('report-result')), -400, scrollable: list);
            await tester.pumpAndSettle();
            expect(csv.hitTestable(), findsNothing);
            await tester.scrollUntilVisible(history, 300, scrollable: list);
            await tester.pumpAndSettle();
            await tester.tap(history);
            await tester.pumpAndSettle();
            expect(find.byKey(const Key('workday-history')), findsOneWidget);
            expect(find.byKey(const ValueKey('closed-workday-CURRENT')), findsNothing);
            await tester.tap(find.byKey(const ValueKey('closed-workday-OLDER')));
            await tester.pumpAndSettle();
            expect(find.byKey(const Key('workday-closed-summary')), findsOneWidget);
            expect(jsonEncode([current, old]), before);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
            await tester.pumpAndSettle();
          });
      }
    }
  }

  testWidgets('employee report and CSV hide business prices and owner-only expenses', (tester) async {
    final summary = _summary('OWNER-CLOSURE', 11);
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
    await tester.pumpWidget(_app(WorkdaySummaryScreen(summary: summary, employee: true)));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('report-result'))).data, '1,00 €');
    expect(find.text('Resultado registrado'), findsNothing);
    expect(find.text('Ingresos por operador'), findsNothing);
    expect(find.text('5,00 USD'), findsNothing);
    final list = find.descendant(of: find.byKey(const Key('workday-report-list')),
      matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Detalle de gastos'), 250, scrollable: list);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Detalle de gastos'));
    await tester.pumpAndSettle();
    expect(find.text('Gasto privado del titular'), findsNothing);
    await tester.scrollUntilVisible(find.byKey(const Key('copy-workday-csv')), 250, scrollable: list);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('copy-workday-csv')));
    await tester.pumpAndSettle();
    expect(copied, WorkdaySummary.csv(summary, employee: true));
    expect(copied, isNot(contains('Gasto privado del titular')));
    expect(copied, isNot(contains('USD')));
    expect(tester.takeException(), isNull);
  });
}
