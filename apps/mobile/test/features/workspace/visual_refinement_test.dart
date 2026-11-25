import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_capture_layout.dart';
import 'package:riderbiz_mobile/features/label_ocr/animated_zone_badge.dart';
import 'package:riderbiz_mobile/features/workspace/route_optimization_overlay.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_components.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_editors.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/features/workspace/workday_screen.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

Future<void> capture(WidgetTester tester, String name) async {
  const folder = String.fromEnvironment('VISUAL_REVIEW_DIR');
  if (folder.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('review-render')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(folder).create(recursive: true);
    await File('$folder/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Widget app(Widget home, {bool dark = false, double scale = 1}) =>
    RepaintBoundary(
      key: const Key('review-render'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: riderBizTheme(
          brightness: dark ? Brightness.dark : Brightness.light,
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: home,
      ),
    );

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Poppins');
    for (final n in [
      'Poppins-Regular.ttf',
      'Poppins-SemiBold.ttf',
      'Poppins-Bold.ttf',
    ]) {
      fonts.addFont(rootBundle.load('assets/fonts/$n'));
    }
    await fonts.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  testWidgets(
    'accepted reading animates then clears while the zone remains for five seconds',
    (tester) async {
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: Stack(
              children: [
                Center(
                  child: AnimatedReadingFeedback(
                    reference: 'saved-1',
                    successTitle: 'Leído',
                    successSubtitle: 'Siguiente paquete',
                  ),
                ),
                Positioned(
                  top: 16,
                  right: 16,
                  width: 108,
                  height: 108,
                  child: AnimatedZoneBadge(
                    readingReference: 'saved-1',
                    zoneIdentifier: 'A1',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Leído'), findsOneWidget);
      expect(find.text('Siguiente paquete'), findsOneWidget);
      expect(find.text('A1'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1800));
      expect(find.text('Siguiente paquete'), findsNothing);
      expect(find.text('A1'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('A1'), findsNothing);
    },
  );
  testWidgets(
    'repeated reading shows Paquete ya leído without a next-package success cue',
    (tester) async {
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: Center(
              child: AnimatedReadingFeedback(
                reference: 'repeat-address-1',
                repeated: true,
                successTitle: 'Leído',
                successSubtitle: 'Siguiente paquete',
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Paquete ya leído'), findsOneWidget);
      expect(find.text('Siguiente paquete'), findsNothing);
      expect(find.text('Esta lectura ya está registrada.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Paquete ya leído'), findsNothing);
    },
  );
  testWidgets('recalculation uses the companion voice without repeating the welcome',
    (tester) async {
      await tester.pumpWidget(app(const Scaffold(body: Stack(
        children: [RouteOptimizationOverlay(initialRoute: false)],
      ))));
      await tester.pumpAndSettle();
      expect(find.text('Estoy optimizando tu ruta'), findsOneWidget);
      expect(find.text('¿Listo para ganar dinero hoy?'), findsNothing);
      expect(find.text('Estamos optimizando tu ruta'), findsNothing);
      expect(tester.takeException(), isNull);
    });

  for (final dark in [false, true]) {
    for (final width in [320.0, 390.0]) {
      testWidgets(
        'compact overlay, profile and chart fit $width dark=$dark at larger text',
        (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 700));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await tester.pumpWidget(
            app(
              const Scaffold(
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: Colors.grey),
                    RouteOptimizationOverlay(),
                  ],
                ),
              ),
              dark: dark,
              scale: 1.3,
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.text('Estoy optimizando tu ruta'), findsOneWidget);
          expect(find.text('¿Listo para ganar dinero hoy?'), findsOneWidget);
          expect(find.textContaining('motor local'), findsNothing);
          expect(tester.takeException(), isNull);
          if (width == 390) {
            await capture(tester, 'optimization-${dark ? 'dark' : 'light'}');
          }
          final store = WorkspaceStore(memoryOnly: true)..name = 'Danny';
          await tester.pumpWidget(
            app(ProfileEditor(store: store), dark: dark, scale: 1.3),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('profile-given-name')), findsOneWidget);
          final input = tester.widget<TextField>(
            find.byKey(const Key('profile-given-name')),
          );
          expect(
            input.decoration!.floatingLabelBehavior,
            FloatingLabelBehavior.always,
          );
          expect(input.decoration!.labelText, 'Nombre de pila');
          expect(tester.takeException(), isNull);
          if (width == 390) {
            await capture(tester, 'profile-${dark ? 'dark' : 'light'}');
          }
          await tester.pumpWidget(
            app(
              Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    WorkPanel(
                      panelKey: const Key('module-accounts'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          workHeading('Balance económico · datos de prueba'),
                          const BalanceBars(
                            income: [18000, 27000, 32000, 12000],
                            expenses: [10000, 14000, 8000, 18000],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              dark: dark,
              scale: 1.3,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('economic-balance-chart')),
            findsOneWidget,
          );
          expect(find.text('Ingresos'), findsOneWidget);
          expect(find.text('Gastos'), findsOneWidget);
          expect(find.text('Balance'), findsOneWidget);
          expect(tester.takeException(), isNull);
          if (width == 390) {
            await capture(tester, 'chart-${dark ? 'dark' : 'light'}');
          }
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
  testWidgets(
    'approved camera feedback renders with the zone and never clips on a phone',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: Color(0xFF41545A)),
                Positioned(
                  left: 18,
                  top: 20,
                  child: Text(
                    'LECTURA DE PAQUETES',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
                Positioned(
                  right: 18,
                  top: 60,
                  width: 108,
                  height: 108,
                  child: AnimatedZoneBadge(
                    readingReference: 'demo1',
                    zoneIdentifier: 'A1',
                  ),
                ),
                Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: AnimatedReadingFeedback(
                      reference: 'demo1',
                      successTitle: 'Leído',
                      successSubtitle: 'Siguiente paquete',
                    ),
                  ),
                ),
              ],
            ),
          ),
          dark: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await capture(tester, 'reading-confirmed');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('an empty balance has a visible chart and honest empty state', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        const Scaffold(
          body: BalanceBars(income: [0, 0, 0, 0], expenses: [0, 0, 0, 0]),
        ),
      ),
    );
    expect(find.byKey(const Key('economic-balance-chart')), findsOneWidget);
    expect(find.text('Sin movimientos registrados'), findsOneWidget);
    expect(find.textContaining('Balance del periodo:'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'simulation stays available with real packages and never changes the real load',
    (tester) async {
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = WorkspaceStore(memoryOnly: true);
      final real = {
        ...fiftyPackageFixture().first,
        'id': 'real-1',
        'fixture': false,
      };
      await store.replaceWorkload([real], 'REAL-LOAD');
      final before = jsonEncode(store.jobs);
      await tester.pumpWidget(
        app(WorkdayScreen(store: store, database: db, initialResume: true)),
      );
      await tester.runAsync(() async {
        await db.select(db.logisticsOperators).get();
      });
      await tester.pumpAndSettle();
      final button = find.byKey(const Key('load-fifty-simulation'));
      await tester.tap(find.byTooltip('Más'));
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 40));
      });
      await tester.pumpAndSettle();
      final demo = tester.widget<WorkdayScreen>(find.byType(WorkdayScreen));
      expect(demo.simulation, isTrue);
      expect(demo.store.jobs, hasLength(50));
      expect(
        demo.store.jobs.where((j) => j['kind'] == 'delivery'),
        hasLength(40),
      );
      expect(
        demo.store.jobs.where((j) => j['kind'] == 'pickup'),
        hasLength(10),
      );
      expect(demo.store.jobs.map((j) => j['zone']).toSet(), hasLength(4));
      expect(demo.store.jobs.every((j) => j['fixture'] == true), isTrue);
      expect(demo.store.zones, hasLength(4));
      expect(jsonEncode(store.jobs), before);
      Navigator.of(tester.element(find.byType(WorkdayScreen))).pop();
      await tester.pumpAndSettle();
      expect(jsonEncode(store.jobs), before);
      expect(store.setup['workRouteId'], 'REAL-LOAD');
      await tester.pumpWidget(const SizedBox());
    },
  );
}
