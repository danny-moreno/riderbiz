import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/accounts_balance_chart.dart';
import 'package:riderbiz_mobile/features/workspace/accounts_snapshot.dart';
import 'package:riderbiz_mobile/features/workspace/work_expense.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

// Synthetic amounts only. Week of Monday 23/11/2026; "today" is Tuesday 24/11.
Map<String, dynamic> _job(int id, DateTime at, int minor) => {
  'id': id, 'kind': 'delivery', 'status': 'delivered',
  'completedAt': at.toIso8601String(), 'carrierId': 'A', 'carrierName': 'A',
  'tariffId': 'T', 'tariffVersionSnapshot': 1,
  'unitPriceMinorSnapshot': minor, 'currencySnapshot': 'EUR'};

WorkspaceStore _store() => WorkspaceStore(memoryOnly: true)
  ..setup = {'workRouteId': 'CHART'}
  ..jobs = [
    _job(1, DateTime(2026, 11, 23, 23, 59), 300), // late Monday stays Monday
    _job(2, DateTime(2026, 11, 24, 0, 1), 700),   // just after midnight is Tuesday
    _job(3, DateTime(2026, 11, 24, 18), 200),
  ]
  ..expenses = [WorkExpense(id: 'E', minor: 50, category: 'Otros', date: DateTime(2026, 11, 24, 9))];

void main() {
  final today = DateTime(2026, 11, 24, 21);
  final week = AccountsRange(AccountsPeriod.week, today);

  test('the week is always Monday to Sunday and future days are not drawn as 0', () {
    final store = _store();
    addTearDown(store.dispose);
    final points = accountsBalancePoints(store, week, employee: false, today: today);
    expect([for (final p in points) accountsSlotAxisLabel(p)],
      ['23/11', '24/11', '25/11', '26/11', '27/11', '28/11', '29/11']);
    expect([for (final p in points) p.future], [false, false, true, true, true, true, true]);
  });

  test('each day is exactly that local day and the sum matches the period', () {
    final store = _store();
    addTearDown(store.dispose);
    final points = accountsBalancePoints(store, week, employee: false, today: today);
    expect([for (final p in points.take(2)) p.income], [300, 900]);
    expect([for (final p in points.take(2)) p.spending], [0, 50]);
    expect([for (final p in points.take(2)) p.balance], [300, 850]);
    final total = AccountsSnapshot.read(store, week, employee: false);
    expect(points.fold<int>(0, (s, p) => s + p.income), total.income);
    expect(points.fold<int>(0, (s, p) => s + p.spending), total.spending);
    expect(points.fold<int>(0, (s, p) => s + p.balance), total.result);
  });

  test('the month goes from day 1 to its last day in Monday–Sunday blocks', () {
    final store = _store();
    addTearDown(store.dispose);
    final month = AccountsRange(AccountsPeriod.month, today);
    final points = accountsBalancePoints(store, month, employee: false, today: today);
    expect([for (final p in points) accountsSlotAxisLabel(p)],
      ['1/11', '2–8', '9–15', '16–22', '23–29', '30/11']);
    expect(points.first.date, DateTime(2026, 11, 1));
    expect(points.last.end, DateTime(2026, 12, 1));
    expect([for (final p in points) p.future], [false, false, false, false, false, true]);
    expect([for (final p in points) p.income], [0, 0, 0, 0, 1200, 0]);
    expect(accountsSlotTitle(points[1]), '2–8 nov');
    final total = AccountsSnapshot.read(store, month, employee: false);
    expect(points.fold<int>(0, (s, p) => s + p.income), total.income);
    expect(points.fold<int>(0, (s, p) => s + p.spending), total.spending);
  });

  test('a month still to come has only future blocks', () {
    final store = _store();
    addTearDown(store.dispose);
    final december = AccountsRange(AccountsPeriod.month, DateTime(2026, 12, 10));
    final points = accountsBalancePoints(store, december, employee: false, today: today);
    expect(points.first.date, DateTime(2026, 12, 1));
    expect(points.last.end, DateTime(2027, 1, 1));
    expect(points.every((p) => p.future), isTrue);
  });

  test('axis labels every slot up to seven and sparse non-overlapping days beyond', () {
    expect(accountsAxisLabels(2), [0, 1]);
    expect(accountsAxisLabels(7), [0, 1, 2, 3, 4, 5, 6]);
    expect(accountsAxisLabels(30), [0, 7, 14, 21, 29]);
    expect(accountsAxisLabels(31), [0, 7, 14, 21, 30]);
    expect(accountsAxisLabels(0), isEmpty);
  });

  Future<void> pump(WidgetTester tester, WorkspaceStore store, AccountsRange range) =>
    tester.pumpWidget(MaterialApp(theme: riderBizTheme(brightness: Brightness.light),
      home: Scaffold(body: SizedBox(width: 320,
        child: AccountsBalanceChart(store: store, range: range, employee: false, today: today)))));

  testWidgets('the week chart labels all seven days', (tester) async {
    final store = _store();
    addTearDown(store.dispose);
    await pump(tester, store, week);
    for (final day in ['23/11', '24/11', '25/11', '29/11']) {
      expect(find.text(day), findsOneWidget);
    }
    expect(find.textContaining('máximo de un día'), findsOneWidget);
    expect(find.text('Toca el gráfico para ver los importes.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('touching a point shows that day; future days cannot be picked', (tester) async {
    final store = _store();
    addTearDown(store.dispose);
    await pump(tester, store, week);
    final area = tester.getRect(find.byKey(const Key('accounts-chart-touch')));
    double x(int i) => area.left + 14 + (area.width - 28) * i / 6;
    await tester.tapAt(Offset(x(1), area.center.dy));
    await tester.pump();
    final selected = find.descendant(of: find.byKey(const Key('accounts-chart-selected')), matching: find.byType(Text));
    String text() => (tester.widget<Text>(selected)).textSpan!.toPlainText();
    expect(text(), contains('mar 24 nov'));
    expect(text(), contains('Ingresos 9,00'));
    expect(text(), contains('Gastos 0,50'));
    expect(text(), contains('Balance 8,50'));
    await tester.tapAt(Offset(x(0), area.center.dy));
    await tester.pump();
    expect(text(), contains('lun 23 nov'));
    await tester.tapAt(Offset(x(6), area.center.dy));
    await tester.pump();
    expect(text(), contains('mar 24 nov'), reason: 'Sunday is in the future: nearest elapsed day');
  });

  testWidgets('the month chart shows weekly blocks and touch gives the block', (tester) async {
    final store = _store();
    addTearDown(store.dispose);
    await pump(tester, store, AccountsRange(AccountsPeriod.month, today));
    expect(find.text('Evolución semanal · EUR'), findsOneWidget);
    expect(find.text('23–29'), findsOneWidget);
    expect(find.textContaining('máximo de una semana'), findsOneWidget);
    final area = tester.getRect(find.byKey(const Key('accounts-chart-touch')));
    await tester.tapAt(Offset(area.right - 14, area.center.dy)); // 30/11 is future: nearest is 23–29
    await tester.pump();
    final text = tester.widget<Text>(find.descendant(of: find.byKey(const Key('accounts-chart-selected')), matching: find.byType(Text)))
      .textSpan!.toPlainText();
    expect(text, contains('23–29 nov'));
    expect(text, contains('Ingresos 12,00'));
  });

  testWidgets('a period not started yet says so instead of drawing zeros', (tester) async {
    final store = _store();
    addTearDown(store.dispose);
    await pump(tester, store, AccountsRange(AccountsPeriod.week, DateTime(2026, 11, 30)));
    expect(find.text('Este periodo aún no ha empezado.'), findsOneWidget);
  });
}
