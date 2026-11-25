import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/dashboard/dashboard_screen.dart';
import 'package:riderbiz_mobile/features/team/team_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_components.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_editors.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_finance.dart';
import 'package:riderbiz_mobile/features/workspace/workday_screen.dart';
import 'package:riderbiz_mobile/features/workspace/vehicle_editor.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Poppins');
    for (final file in [
      'Poppins-Regular.ttf',
      'Poppins-SemiBold.ttf',
      'Poppins-Bold.ttf',
    ]) {
      loader.addFont(rootBundle.load('assets/fonts/$file'));
    }
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  test(
    'local workspace persists profile, layout, expenses, setup and zones',
    () async {
      String? saved;
      final store = WorkspaceStore(
        readData: () async => saved,
        writeData: (s) async {
          saved = s;
        },
      );
      await store.saveProfile('Danny', null);
      await store.saveLayout(['accounts', 'quick'], ['expense', 'reports']);
      await store.addExpense(
        WorkExpense(
          id: 'e1',
          minor: 1234,
          category: 'Combustible',
          date: DateTime(2026, 11, 2),
        ),
      );
      await store.saveSetup({'step': 7, 'role': 'owner'});
      await store.saveZones(
        proposedZones([
          {
            'id': 'a',
            'name': 'Villava',
            'cps': ['31610'],
          },
        ]),
      );
      final loaded = WorkspaceStore(
        readData: () async => saved,
        writeData: (_) async {},
      );
      await loaded.load();
      expect(loaded.name, 'Danny');
      expect(loaded.modules.first, 'accounts');
      expect(loaded.expenses.single.minor, 1234);
      expect(loaded.setup['step'], 7);
      expect(loaded.zones.single['label'], 'A1');
    },
  );
  test(
    'legacy default dashboard shows team and saved customization survives',
    () async {
      var saved = jsonEncode({
        'version': 1,
        'modules': ['quick', 'accounts', 'reports'],
        'shortcuts': ['scanner', 'deliveries', 'expense', 'vehicle'],
      });
      WorkspaceStore open() => WorkspaceStore(
        readData: () async => saved,
        writeData: (data) async {
          saved = data;
        },
      );
      final store = open();
      await store.load();
      expect(store.modules, ['quick', 'accounts', 'reports', 'team']);
      expect(store.shortcuts, ['vehicle', 'profile', 'admin', 'expense']);
      await store.saveLayout(['quick', 'accounts', 'reports'], ['scanner']);
      final reopened = open();
      await reopened.load();
      expect(reopened.modules, ['quick', 'accounts', 'reports']);
      expect(reopened.shortcuts, ['scanner']);
      store.dispose();
      reopened.dispose();
    },
  );
  test(
    'failed write rolls back expense and does not acknowledge it as saved',
    () async {
      final store = WorkspaceStore(
        readData: () async => null,
        writeData: (_) async => throw StateError('disk'),
      );
      await expectLater(
        store.addExpense(
          WorkExpense(
            id: 'e1',
            minor: 100,
            category: 'Otros gastos',
            date: DateTime.now(),
          ),
        ),
        throwsStateError,
      );
      expect(store.expenses, isEmpty);
    },
  );
  test(
    'corrupt stored expenses are rejected without replacing the saved data',
    () async {
      final saved = jsonEncode({
        'version': 1,
        'expenses': [
          {'id': 'bad', 'minor': -1, 'category': 'x', 'date': '2026-01-01'},
        ],
      });
      var writes = 0;
      final store = WorkspaceStore(
        readData: () async => saved,
        writeData: (_) async {
          writes++;
        },
      );
      await expectLater(store.load(), throwsFormatException);
      expect(writes, 0);
    },
  );
  test('fixture is exactly 40 deliveries and 10 pickups across four zones', () {
    final jobs = fiftyPackageFixture();
    expect(jobs.length, 50);
    expect(jobs.where((j) => j['kind'] == 'delivery').length, 40);
    expect(jobs.where((j) => j['kind'] == 'pickup').length, 10);
    expect(jobs.map((j) => j['zone']).toSet().length, 4);
    expect(jobs.every(unresolvedJob), isTrue);
  });
  for (final width in [320.0, 390.0, 1000.0]) {
    testWidgets(
      'approved native hierarchy and working destinations at $width',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = Size(width, 1100);
        addTearDown(tester.view.reset);
        final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final store = WorkspaceStore(memoryOnly: true);
        store.name = 'Danny';
        await tester.pumpWidget(
          RepaintBoundary(
            key: const Key('native-render'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: riderBizTheme(),
              home: DashboardScreen(
                database: db,
                store: store,
                validationBuilder: (_) => const SizedBox(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Hola, Danny.'), findsOneWidget);
        final expenseShortcut = find.byKey(const Key('quick-shortcut-expense'));
        await tester.scrollUntilVisible(expenseShortcut, 240);
        await tester.pumpAndSettle();
        final shortcutRects = [
          for (final id in WorkspaceStore.defaultShortcuts)
            tester.getRect(find.byKey(ValueKey('quick-shortcut-$id'))),
        ];
        for (final rect in shortcutRects) {
          expect(rect.top, closeTo(shortcutRects.first.top, .01));
          expect(rect.width, closeTo(shortcutRects.first.width, .01));
        }
        expect(
          find.descendant(of: expenseShortcut, matching: find.byIcon(Icons.add_card_outlined)),
          findsOneWidget,
        );
        final reportsCard = find.byKey(const Key('module-reports'));
        await tester.scrollUntilVisible(reportsCard, 240);
        await tester.pumpAndSettle();
        expect(find.descendant(of: reportsCard, matching: find.text('Revisar informe')), findsOneWidget);
        await tester.tap(find.descendant(of: reportsCard, matching: find.text('Revisar informe')));
        await tester.pumpAndSettle();
        expect(find.text('Copiar resumen CSV'), findsOneWidget);
        await tester.tap(find.text('Inicio').last);
        await tester.pumpAndSettle();
        final teamCard = find.byKey(const Key('module-team'));
        await tester.scrollUntilVisible(teamCard, 240);
        await tester.pumpAndSettle();
        expect(find.descendant(of: teamCard, matching: find.text('Ver equipo')), findsOneWidget);
        final customize = find.byKey(const Key('dashboard-customize-entry'));
        await tester.scrollUntilVisible(customize, 240);
        await tester.pumpAndSettle();
        expect(find.descendant(of: customize, matching: find.byIcon(Icons.settings_outlined)), findsOneWidget);
        await tester.tap(find.descendant(of: customize, matching: find.text('Personalizar mi inicio')));
        await tester.pumpAndSettle();
        expect(find.byType(DashboardEditor), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Hola, Danny.'), -240);
        await tester.pumpAndSettle();
        const renderDir = String.fromEnvironment('NATIVE_RENDER_DIR');
        Future<void> capture(String name) async {
          if (renderDir.isEmpty || width != 390) return;
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const Key('native-render')),
          );
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 1.5);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await Directory(renderDir).create(recursive: true);
            await File(
              '$renderDir/$name.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        await tester.runAsync(
          () => precacheImage(
            const AssetImage('assets/brand/riderbiz-color-light.png'),
            tester.element(find.byKey(const Key('native-render'))),
          ),
        );
        await tester.pumpAndSettle();
        await capture('dashboard');

        final profile = tester.getRect(
          find.byKey(const Key('approved-profile')),
        );
        final shift = tester.getRect(find.byKey(const Key('approved-shift')));
        final greeting = tester.getRect(find.text('Hola, Danny.'));
        expect(shift.top - greeting.bottom, greaterThanOrEqualTo(11.9));
        final avatar = find.descendant(
          of: find.byTooltip('Personalizar perfil'),
          matching: find.byType(WorkAvatar),
        );
        expect(avatar, findsOneWidget);
        expect(MediaQuery.sizeOf(tester.element(avatar)).width, width);
        final photo = tester.getRect(avatar);
        expect(photo.center.dx, closeTo(profile.center.dx, .01));
        expect(photo.width, width <= 360 ? 96 : 104);
        expect(
          photo.bottom,
          lessThan(tester.getRect(find.text('Al mando')).top),
        );
        final nav = find.byKey(const Key('dashboard-bottom-navigation'));
        final labels = tester
            .widgetList<Text>(
              find.descendant(of: nav, matching: find.byType(Text)),
            )
            .map((text) => text.data);
        expect(labels, ['Inicio', 'Jornada', 'Reparto', 'Equipo']);
        await tester.tap(
          find.descendant(of: nav, matching: find.text('Jornada')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Preparación de jornada'), findsOneWidget);
        expect(nav, findsOneWidget);
        expect(find.text('Escanear entrega'), findsOneWidget);
        await tester.tap(find.text('Recogidas').first);
        await tester.pumpAndSettle();
        expect(find.text('Escanear recogida'), findsOneWidget);
        await tester.tap(
          find.descendant(of: nav, matching: find.text('Reparto')),
        );
        await tester.pumpAndSettle();
        expect(find.byTooltip('Más'), findsOneWidget);
        expect(find.text('Ir a Preparación'), findsOneWidget);
        expect(find.text('Preparación de jornada'), findsNothing);
        await tester.tap(
          find.descendant(of: nav, matching: find.text('Inicio')),
        );
        await tester.pumpAndSettle();
        final accounts = find.byKey(const Key('dashboard-accounts-entry'));
        await tester.scrollUntilVisible(accounts, 240);
        await tester.tap(
          find.descendant(of: accounts, matching: find.text('Cuentas')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('accounts-screen')), findsOneWidget);
        expect(find.text('Cuentas'), findsWidgets);
        await capture('accounts');
        final reports = find.byKey(const Key('accounts-reports'));
        await tester.tap(find.byTooltip('Más'));
        await tester.pumpAndSettle();
        await tester.tap(reports);
        await tester.pumpAndSettle();
        expect(find.text('Copiar resumen CSV'), findsOneWidget);
        await capture('reports');
        await tester.tap(find.byTooltip('Más').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Personalizar perfil').last);
        await tester.pumpAndSettle();
        await capture('profile');
        final name = find.byKey(const Key('profile-given-name'));
        await tester.enterText(name, 'Nuevo alias');
        await tester.tap(find.text('Guardar perfil'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Inicio').last);
        await tester.pumpAndSettle();
        expect(find.text('Hola, Nuevo alias.'), findsOneWidget);
        expect(find.text('Sección pendiente de implementación.'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'basic workspace exposes no business accounting or fiscal navigation',
    (tester) async {
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await tester.pumpWidget(
        MaterialApp(
          home: DashboardScreen(
            database: db,
            store: WorkspaceStore(memoryOnly: true),
            presentation: AccountPresentation.employee,
            validationBuilder: (_) => const SizedBox(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cuentas'), findsNothing);
      expect(find.text('Informes fiscales'), findsNothing);
      expect(find.text('Jornada').last, findsOneWidget);
      expect(find.text('Reparto'), findsOneWidget);
      await tester.tap(find.byTooltip('Más').last);
      await tester.pumpAndSettle();
      expect(find.text('Gastos'), findsOneWidget);
      expect(find.text('Resumen'), findsOneWidget);
    },
  );
  test(
    'monthly expense and CSV preserve exact cents, pending jobs have no income',
    () async {
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = WorkspaceStore(memoryOnly: true);
      await store.addExpense(
        WorkExpense(
          id: 'e',
          minor: 125,
          category: 'Otros gastos',
          date: DateTime(2026, 11, 1),
        ),
      );
      final finance = await WorkspaceFinance.load(
        db,
        store,
        DateTime(2026, 11),
      );
      expect(finance.income, 0);
      expect(finance.spending, 125);
      expect(finance.csv(employee: true), contains('1.25'));
    },
  );
}
