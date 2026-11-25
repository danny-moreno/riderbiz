import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/dashboard/dashboard_screen.dart';
import 'package:riderbiz_mobile/features/startup/riderbiz_startup_gate.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_palette.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

Future<void> capture(WidgetTester tester, String name) async {
  const folder = String.fromEnvironment('EVOLUTION_REVIEW_DIR');
  if (folder.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('evolution-render')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(folder).create(recursive: true);
    await File('$folder/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Widget reviewApp(Widget home, bool dark, {bool reduced = false}) =>
    RepaintBoundary(
      key: const Key('evolution-render'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: riderBizTheme(
          brightness: dark ? Brightness.dark : Brightness.light,
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: child!,
        ),
        home: home,
      ),
    );

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Poppins');
    for (final name in ['Regular', 'SemiBold', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Poppins-$name.ttf'));
    }
    await fonts.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  test('surface and action labels preserve contrast in both appearances', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return (math.max(x, y) + .05) / (math.min(x, y) + .05);
    }

    for (final p in [RiderBizPalette.light, RiderBizPalette.dark]) {
      for (final background in [p.background, p.surface, p.soft, p.fiscal]) {
        for (final text in [p.foreground, p.muted, p.aquaInk]) {
          expect(contrast(text, background), greaterThanOrEqualTo(4.5));
        }
      }
      expect(
        contrast(RiderBizPalette.midnight, RiderBizPalette.aqua),
        greaterThanOrEqualTo(4.5),
      );
      expect(contrast(p.chartExpense, p.surface), greaterThanOrEqualTo(3));
    }
  });

  for (final dark in [false, true]) {
    for (final reduced in [false, true]) {
      testWidgets('startup journey is finite and respects reduced motion '
          'dark=$dark reduced=$reduced', (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 700));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          reviewApp(
            RiderBizStartupGate(
              dashboardBuilder: (_, ready, failed) => const Scaffold(),
            ),
            dark,
            reduced: reduced,
          ),
        );
        await tester.runAsync(
          () => Future.wait([
            for (final asset in [
              'riderbiz-isotype.png',
              'riderbiz-truck-rb-operativo.png',
              'riderbiz-truck-approved-board.png',
              'riderbiz-color-light.png',
              'riderbiz-color-dark.png',
            ])
              precacheImage(
                AssetImage('assets/brand/$asset'),
                tester.element(find.byKey(const Key('riderbiz-brand-motion'))),
              ),
          ]),
        );
        await tester.pump();
        final van = find.byKey(const Key('riderbiz-moving-van'));
        final first = tester.getTopLeft(van);
        await tester.pump(const Duration(milliseconds: 800));
        final middle = tester.getTopLeft(van);
        if (reduced) {
          expect(first.dx, middle.dx);
        } else {
          expect(middle.dx, greaterThan(first.dx));
        }
        final loading = find.byKey(const Key('riderbiz-startup-loading'));
        final expected = dark ? RiderBizPalette.night : RiderBizPalette.paper;
        expect(
          Theme.of(tester.element(loading)).scaffoldBackgroundColor,
          expected,
        );
        await capture(tester, 'startup-$dark-$reduced');
        await tester.pump(const Duration(milliseconds: 1100));
        final last = tester.getTopLeft(van);
        await tester.pump(const Duration(seconds: 3));
        expect(tester.getTopLeft(van).dx, last.dx);
        expect(find.text('Mueve.'), findsOneWidget);
        expect(find.text('Entrega.'), findsOneWidget);
        expect(find.text('Crece.'), findsOneWidget);
        expect(
          find.byKey(const Key('riderbiz-startup-loading')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
    testWidgets('evolved dashboard and accounts use stored data dark=$dark', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 1060));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
      final store = WorkspaceStore(memoryOnly: true)
        ..name = 'Danny'
        ..appearance = dark ? 'dark' : 'light';
      try {
        await tester.pumpWidget(
          reviewApp(
            DashboardScreen(
              database: database,
              store: store,
              validationBuilder: (_) => const Scaffold(),
            ),
            dark,
          ),
        );
        await tester.runAsync(
          () => database.select(database.syntheticPackages).get(),
        );
        await tester.pumpAndSettle();
        final greeting = find.text('Hola, Danny.');
        expect(greeting, findsOneWidget);
        final shift = tester.getRect(find.byKey(const Key('approved-shift')));
        expect(
          shift.top - tester.getRect(greeting).bottom,
          greaterThanOrEqualTo(11.9),
        );
        final theme = Theme.of(tester.element(greeting));
        final expectedBackground = dark
            ? const Color(0xFF030D2C)
            : const Color(0xFFFAFAFA);
        final expectedCard = dark ? const Color(0xFF091739) : Colors.white;
        final expectedOutline = dark
            ? const Color(0xFFF7F8FC)
            : const Color(0xFF080F27);
        expect(theme.scaffoldBackgroundColor, expectedBackground);
        final card =
            tester
                    .widget<Container>(find.byKey(const Key('approved-shift')))
                    .decoration!
                as BoxDecoration;
        expect(card.color, expectedCard);
        final rest = <WidgetState>{};
        expect(
          theme.outlinedButtonTheme.style!.side!.resolve(rest)!.color,
          expectedOutline,
        );
        expect(
          theme.filledButtonTheme.style!.backgroundColor!.resolve(rest),
          RiderBizPalette.volt,
        );
        final colors = theme.extension<RiderBizColors>()!;
        final existing = dark ? RiderBizColors.dark : RiderBizColors.light;
        expect(colors.delivered, existing.delivered);
        expect(colors.pending, existing.pending);
        expect(colors.rescheduled, existing.rescheduled);
        await capture(tester, 'dashboard-$dark');
        final accounts = find.byKey(const Key('dashboard-accounts-entry'));
        await tester.scrollUntilVisible(accounts, 240);
        await tester.tap(
          find.descendant(of: accounts, matching: find.text('Cuentas')),
        );
        await tester.pumpAndSettle();
        final accounting = find.text('Cuentas');
        expect(accounting, findsWidgets);
        expect(
          Theme.of(tester.element(accounting.first)).scaffoldBackgroundColor,
          expectedBackground,
        );
        expect(find.text('0,00 €'), findsWidgets);
        await capture(tester, 'accounts-$dark');
        expect(store.jobs, isEmpty);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(database.close);
        store.dispose();
      }
    });
  }
}
