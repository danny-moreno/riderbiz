import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/accounts_screen.dart';
import 'package:riderbiz_mobile/features/workspace/accounts_snapshot.dart';
import 'package:riderbiz_mobile/features/workspace/workday_summary.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_finance.dart' show euro;
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

/// Danny, 05-12-2026: closing the workday opens «Cuentas» on that day with the
/// whole report, instead of a separate report screen. Fictitious data only.

Map<String, dynamic> _job(int id, String status, {int? price, String kind = 'delivery'}) => {
  'id': id, 'kind': kind, 'status': status, 'fixture': true,
  'completedAt': DateTime.now().toUtc().toIso8601String(),
  'carrierId': 'C', 'carrierName': 'NACEX',
  if (price != null) ...{'tariffId': 'T', 'tariffVersionSnapshot': 1,
    'unitPriceMinorSnapshot': price, 'currencySnapshot': 'EUR', 'vatIncludedSnapshot': false},
};

Future<WorkspaceStore> _closed() async {
  final store = WorkspaceStore(memoryOnly: true, isSimulation: true)
    ..name = 'Persona de prueba'
    ..setup = {'workRouteId': 'CUENTAS', 'role': 'owner'}
    ..shiftStarted = true
    ..jobs = [
      for (var i = 0; i < 8; i++) _job(i, 'delivered', price: 250),
      _job(8, deliveredAtPoint, price: 250),
      _job(9, 'collected', price: 200, kind: 'pickup'),
      _job(10, 'delivered'),
      {'id': 11, 'kind': 'delivery', 'status': 'absent', 'resolved': true, 'fixture': true},
    ];
  await store.closeWorkday();
  return store;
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

  for (final dark in [false, true]) {
    final mode = dark ? 'oscuro' : 'claro';
    testWidgets('close opens «Cuentas» on the day with the whole report, dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = await _closed();
      addTearDown(store.dispose);
      final closure = store.currentWorkdayClosure!;
      var fixes = 0;
      await tester.pumpWidget(_app(AccountsScreen(store: store, employee: false,
        initialPeriod: AccountsPeriod.day, initialDate: DateTime.now(), closedNow: closure,
        onAddExpense: () {}, onHistory: () {}, onReports: (_) {},
        onFixUnpriced: (_) => fixes++), dark: dark));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('accounts-workday-saved')), findsOneWidget);
      // 9 deliveries at 2,50 (one at a pickup point) and 1 pickup at 2,00.
      expect(find.text('Ingresos sin IVA'), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('accounts-income'))).data, euro(2450));
      await _shot(tester, 'cuentas_cierre_$mode');
      final unpriced = find.byKey(const Key('accounts-unpriced'));
      await tester.scrollUntilVisible(unpriced, 200,
        scrollable: find.descendant(of: find.byKey(const Key('accounts-list')), matching: find.byType(Scrollable)).first);
      await tester.tap(unpriced);
      expect(fixes, 1);
      final activity = find.byKey(ValueKey('accounts-activity-${closure['id']}'));
      await tester.scrollUntilVisible(activity, 200,
        scrollable: find.descendant(of: find.byKey(const Key('accounts-list')), matching: find.byType(Scrollable)).first);
      await tester.pumpAndSettle();
      expect(find.text('Tu reparto'), findsOneWidget);
      await _shot(tester, 'cuentas_cierre_reparto_$mode');
      final copy = find.byKey(const Key('accounts-copy-csv'));
      await tester.scrollUntilVisible(copy, 200,
        scrollable: find.descendant(of: find.byKey(const Key('accounts-list')), matching: find.byType(Scrollable)).first);
      await tester.pumpAndSettle();
      await _shot(tester, 'cuentas_cierre_final_$mode');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('«Cuentas» on «Semana» hides the day detail; on another day the saved line is gone',
    (tester) async {
      final store = await _closed();
      addTearDown(store.dispose);
      final closure = store.currentWorkdayClosure!;
      await tester.pumpWidget(_app(AccountsScreen(store: store, employee: false,
        initialDate: DateTime.now(), closedNow: closure,
        onAddExpense: () {}, onHistory: () {}, onReports: (_) {})));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('accounts-activity-${closure['id']}')), findsNothing);
      expect(find.byKey(const Key('accounts-workday-saved')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('accounts-period-day')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('accounts-workday-saved')), findsOneWidget);
      await tester.tap(find.byTooltip('Periodo anterior'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('accounts-workday-saved')), findsNothing);
    });
}
