import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart'
    show RiderBizDatabase;
import 'package:riderbiz_mobile/features/onboarding/native_access_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workday_screen.dart';
import 'package:riderbiz_mobile/features/workspace/vehicle_editor.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_editors.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

Widget app(Widget child, {bool dark = false, double scale = 1}) =>
    RepaintBoundary(
      key: const Key('spacing-render'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: riderBizTheme(
          brightness: dark ? Brightness.dark : Brightness.light,
        ),
        builder: (context, screen) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: screen!,
        ),
        home: child,
      ),
    );

Future<void> capture(WidgetTester tester, String name) async {
  const folder = String.fromEnvironment('VISUAL_REVIEW_DIR');
  if (folder.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('spacing-render')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(folder).create(recursive: true);
    await File('$folder/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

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
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final dark in [false, true]) {
    for (final size in [
      const Size(320, 568),
      const Size(390, 780),
      const Size(844, 390),
    ]) {
      testWidgets(
        'access separates actions and scrolls without overflow dark=$dark size=$size',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          var reviewed = false;
          await tester.pumpWidget(
            app(
              NativeAccessScreen(
                localReview: true,
                onReview: () => reviewed = true,
              ),
              dark: dark,
              scale: 1.6,
            ),
          );
          await tester.pumpAndSettle();
          final password = find.byKey(const Key('access-password')),
              fingerprint = find.byKey(const Key('access-fingerprint')),
              review = find.byKey(const Key('access-local-review'));
          final a = tester.getRect(password),
              b = tester.getRect(fingerprint),
              c = tester.getRect(review);
          expect(b.top - a.bottom, closeTo(12, .01));
          expect(c.top - b.bottom, closeTo(20, .01));
          expect(a.width, b.width);
          expect(b.width, c.width);
          expect(tester.widget<FilledButton>(password).onPressed, isNull);
          expect(tester.widget<OutlinedButton>(fingerprint).onPressed, isNull);
          await tester.ensureVisible(review);
          await tester.pumpAndSettle();
          await tester.tap(review);
          expect(reviewed, isTrue);
          if (size.width == 390) await capture(tester, 'access-spaced-$dark');
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
    testWidgets(
      'preparation keeps the route action fixed while the content scrolls dark=$dark',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final store = WorkspaceStore(memoryOnly: true);
        await store.replaceWorkload(fiftyPackageFixture(), 'SPACING-TEST');
        await tester.pumpWidget(
          app(
            WorkdayScreen(store: store, database: db, simulation: true),
            dark: dark,
            scale: 1.3,
          ),
        );
        await tester.pumpAndSettle();
        final route = find.byKey(const Key('workday-prepare-route'));
        expect(route.hitTestable(), findsOneWidget);
        final top = tester.getTopLeft(route);
        final overview = find.text('Ingresos estimados de la ruta');
        await tester.scrollUntilVisible(overview, 180);
        await tester.pumpAndSettle();
        expect(find.text('Paquetes registrados'), findsOneWidget);
        expect(tester.getTopLeft(route), top);
        expect(route.hitTestable(), findsOneWidget);
        await capture(tester, 'preparation-spaced-$dark');
        expect(store.jobs, hasLength(50));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'profile save and cancel retain separate touch areas dark=$dark',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final store = WorkspaceStore(memoryOnly: true)
          ..name = 'Danny'
          ..photoPath = '/no-photo.img';
        await tester.pumpWidget(
          app(ProfileEditor(store: store), dark: dark, scale: 1.3),
        );
        await tester.pumpAndSettle();
        final save = find.widgetWithText(FilledButton, 'Guardar perfil'),
            cancel = find.widgetWithText(TextButton, 'Cancelar cambios');
        await tester.scrollUntilVisible(
          cancel,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          tester.getRect(cancel).top - tester.getRect(save).bottom,
          greaterThanOrEqualTo(11.9),
        );
        await capture(tester, 'profile-spaced-$dark');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'suggestion fields have room between their input areas dark=$dark',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          app(
            SuggestionsScreen(store: WorkspaceStore(memoryOnly: true)),
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        final fields = find.byType(TextField);
        final category = find.byType(DropdownButtonFormField<String>);
        expect(
          tester.getRect(category).top - tester.getRect(fields.first).bottom,
          greaterThanOrEqualTo(17.9),
        );
        expect(
          tester.getRect(fields.last).top - tester.getRect(category).bottom,
          greaterThanOrEqualTo(17.9),
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  for (final dark in [false, true]) {
    testWidgets(
      'empty vehicle configuration still shows an honest reference drawing dark=$dark',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final store = WorkspaceStore(memoryOnly: true);
        await tester.pumpWidget(app(VehicleEditor(store: store), dark: dark));
        await tester.pumpAndSettle();
        final paint =
            tester
                    .widget<CustomPaint>(
                      find.byKey(const Key('van-layout-paint')),
                    )
                    .painter!
                as VanPainter;
        expect(paint.zones, hasLength(4));
        expect(paint.selected, -1);
        expect(store.zones, isEmpty);
        expect(
          tester.getRect(find.byKey(const Key('van-layout-preview'))).bottom,
          lessThan(780),
        );
        await capture(tester, 'van-reference-$dark');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'actual fifty-package simulation opens a visible four-zone van without changing real work dark=$dark',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final store = WorkspaceStore(memoryOnly: true)..name = 'Danny';
        await store.replaceWorkload([
          {
            'id': 'real-1',
            'stop': 'real-stop',
            'zone': 'R1',
            'kind': 'delivery',
            'status': 'pending',
            'fixture': false,
            'coordinatesVerified': true,
            'address': 'Dirección de prueba',
            'cp': '31610',
          },
        ], 'REAL-PRESERVED');
        await tester.pumpWidget(
          app(
            WorkdayScreen(store: store, database: db, initialResume: true),
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        final demo = find.byKey(const Key('load-fifty-simulation'));
        expect(find.text('Modo simulación'), findsNothing);
        expect(demo, findsNothing);
        await tester.tap(find.byTooltip('Más'));
        await tester.pumpAndSettle();
        await tester.tap(demo);
        await tester.pumpAndSettle();
        final vehicle = find.widgetWithText(OutlinedButton, 'Zonas de carga');
        await tester.scrollUntilVisible(
          vehicle,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(vehicle);
        await tester.pumpAndSettle();
        final paint =
            tester
                    .widget<CustomPaint>(
                      find.byKey(const Key('van-layout-paint')),
                    )
                    .painter!
                as VanPainter;
        expect(paint.zones, hasLength(4));
        expect(paint.zones.map((z) => z['label']), ['A1', 'B2', 'C3', 'D4']);
        for (final zone in paint.zones) {
          for (final key in ['x', 'y', 'w', 'h']) {
            expect(zone[key], isA<num>());
          }
          expect((zone['x'] as num) + (zone['w'] as num), lessThanOrEqualTo(1));
        }
        expect(
          tester.getRect(find.byKey(const Key('van-layout-preview'))).bottom,
          lessThan(780),
        );
        await capture(tester, 'van-simulation-$dark');
        expect(store.jobs.single['id'], 'real-1');
        expect(store.zones, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'old zones without drawing data get a usable draft without an automatic save dark=$dark',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 850));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final store = WorkspaceStore(memoryOnly: true)
          ..zones = [
            for (var i = 0; i < 4; i++)
              {
                'id': 'z$i',
                'label': '${String.fromCharCode(65 + i)}${i + 1}',
                'name': 'Zona $i',
                'color': 0xFF22C8B7,
                'areaIds': <String>[],
                'target': 20,
              },
          ];
        await tester.pumpWidget(app(VehicleEditor(store: store), dark: dark));
        await tester.pumpAndSettle();
        final paint =
            tester
                    .widget<CustomPaint>(
                      find.byKey(const Key('van-layout-paint')),
                    )
                    .painter!
                as VanPainter;
        expect(
          paint.zones.every((z) => z['w'] is num && z['h'] is num),
          isTrue,
        );
        await tester.tap(find.byKey(const Key('customize-vehicle-layout')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('zone-to-space')));
        await tester.tap(find.byKey(const Key('zone-to-space')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('van-tool-resize')));
        await tester.tap(find.byKey(const Key('van-tool-resize')));
        await tester.ensureVisible(find.byKey(const Key('van-layout-preview')));
        await tester.pumpAndSettle();
        final editablePreview = tester.getRect(
          find.byKey(const Key('van-layout-preview')),
        );
        final draft = tester.widget<CustomPaint>(
          find.byKey(const Key('van-layout-paint')),
        ).painter! as VanPainter;
        final cargo = draft.reference.cargoBounds(editablePreview.size);
        final original = Map<String, dynamic>.from(draft.zones.first);
        final start = editablePreview.topLeft + cargo.topLeft + Offset(
          cargo.width * ((original['x'] as num) + (original['w'] as num) / 2),
          cargo.height * ((original['y'] as num) + (original['h'] as num) / 2),
        );
        // First cross the drag threshold, then send a real resize update.
        final gesture = await tester.startGesture(start);
        await gesture.moveBy(const Offset(30, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(16, 14));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        final edited =
            tester
                    .widget<CustomPaint>(
                      find.byKey(const Key('van-layout-paint')),
                    )
                    .painter!
                as VanPainter;
        expect(edited.zones.first['w'], isNot(.29));
        expect(edited.zones.first['w'] as num, greaterThan(0));
        expect(edited.zones.first['w'] as num, greaterThan(original['w'] as num));
        expect((edited.zones.first['x'] as num) + (edited.zones.first['w'] as num), lessThanOrEqualTo(1));
        expect(store.zones.every((z) => !z.containsKey('w')), isTrue);
        expect(store.zones.every((z) => !z.containsKey('h')), isTrue);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
