import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/vehicle_editor.dart';
import 'package:riderbiz_mobile/features/workspace/vehicle_reference.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';
import 'package:riderbiz_mobile/theme/riderbiz_logo.dart';
import 'package:riderbiz_mobile/features/workspace/zone_color_picker.dart';

Widget app(WorkspaceStore store, {bool dark = false, double scale = 1}) =>
    RepaintBoundary(
      key: const Key('vehicle-review'),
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
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => VehicleEditor(store: store),
                  ),
                ),
                child: const Text('Abrir furgoneta'),
              ),
            ),
          ),
        ),
      ),
    );
Future<void> open(WidgetTester tester) async {
  await tester.tap(find.text('Abrir furgoneta'));
  await tester.pumpAndSettle();
}

Future<void> reveal(WidgetTester tester, Finder finder) async {
  tester.testTextInput.hide();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await reveal(tester, finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void expectToolContrast(WidgetTester tester) {
  for (final tool in ['move', 'resize']) {
    final finder = find.byKey(ValueKey('van-tool-$tool'));
    final chip = tester.widget<ChoiceChip>(finder);
    final theme = Theme.of(tester.element(finder));
    final background = chip.selected
        ? chip.selectedColor!
        : theme.chipTheme.backgroundColor!;
    final foregrounds = [chip.labelStyle!.color!, (chip.avatar! as Icon).color!];
    for (final foreground in foregrounds) {
      final light = foreground.computeLuminance();
      final dark = background.computeLuminance();
      final contrast = light > dark
          ? (light + .05) / (dark + .05)
          : (dark + .05) / (light + .05);
      expect(contrast, greaterThanOrEqualTo(4.5),
          reason: '$tool selected=${chip.selected}: readable text and icon');
    }
  }
}

Future<void> capture(WidgetTester tester, String name) async {
  const folder = String.fromEnvironment('VEHICLE_REVIEW_DIR');
  if (folder.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('vehicle-review')),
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
    for (final name in ['Regular', 'SemiBold', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Poppins-$name.ttf'));
    }
    await fonts.load();
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  test('all models preserve floor proportions and recommended aisle at every viewport', () {
    for (final reference in VehicleReference.presets) {
      for (final size in [const Size(240, 500), const Size(320, 390), const Size(700, 220)]) {
        final floor = reference.cargoBounds(size);
        expect(floor.width / floor.height, closeTo(reference.widthMm / reference.lengthMm, .00001));
        expect(floor.left, greaterThanOrEqualTo(0));
        expect(floor.right, lessThanOrEqualTo(size.width));
        expect(floor.bottom, lessThanOrEqualTo(size.height));
      }
      for (final zone in proposedZones([{'id': 'a'}, {'id': 'b'}, {'id': 'c'}, {'id': 'd'}])) {
        final left = (zone['x'] as num).toDouble(), right = left + (zone['w'] as num);
        final halfAisle = 450 / reference.widthMm / 2;
        expect(right <= .5 - halfAisle || left >= .5 + halfAisle, isTrue);
      }
    }
  });
  test('stored additional model retains identity and valid physical dimensions', () {
    final setup = <String, dynamic>{'vehicleLayout': {
      'model': 'saved-van', 'name': 'Furgoneta guardada', 'lengthMm': 3300, 'widthMm': 1800,
      'wheelGapMm': 1400, 'source': 'local',
    }};
    final model = VehicleReference.fromSetup(setup);
    expect(model.id, 'saved-van');
    expect(model.toJson()['name'], 'Furgoneta guardada');
    expect(VehicleReference.optionsForSetup(setup).last.id, model.id);
    expect(model.cargoBounds(const Size(300, 500)).width / model.cargoBounds(const Size(300, 500)).height,
      closeTo(1800 / 3300, .00001));
  });
  test('optional real dimensions reject invalid and nonfinite values', () {
    for (final value in [null, <String, dynamic>{}, {'width': 60.5, 'depth': 40, 'height': 35}]) {
      expect(validZoneDimensions(value), isTrue);
    }
    for (final value in ['60', {'width': 0}, {'width': -1}, {'height': double.nan},
      {'width': double.infinity}, {'depth': 'invalid'}, {'length': 30}]) {
      expect(validZoneDimensions(value), isFalse);
    }
  });
  for (final dark in [false, true]) {
    testWidgets('two screens save model container dimensions maximum and color together dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      String? saved; var writes = 0;
      final store = WorkspaceStore(readData: () async => saved, writeData: (value) async { saved = value; writes++; });
      addTearDown(store.dispose);
      await store.saveSetup({'completed': true, 'role': 'owner'});
      final initialWrites = writes;
      await tester.pumpWidget(app(store, dark: dark)); await open(tester);
      expect(find.byType(RiderBizLogo), findsOneWidget);
      await capture(tester, 'vehicle-reference-$dark');
      await tapVisible(tester, find.byKey(const Key('customize-vehicle-layout')));
      expect(store.zones, isEmpty); expect(writes, initialWrites);
      await tapVisible(tester, find.byKey(const Key('add-vehicle-zone')));
      await tapVisible(tester, find.byKey(const Key('zone-to-space')));
      await tapVisible(tester, find.byKey(const Key('vehicle-reference')));
      await tester.tap(find.text('Renault Trafic L2H1').last); await tester.pumpAndSettle();
      expect(find.byKey(const Key('space-color-rail')), findsOneWidget);
      expect(find.byKey(const Key('save-vehicle-layout')).hitTestable(), findsNothing);
      await capture(tester, 'vehicle-space-$dark');
      await tapVisible(tester, find.byKey(const Key('space-to-zone')));
      for (final entry in {
        'zone-label-0': 'C8', 'zone-name-0': 'Centro', 'zone-target-0': '35',
        'zone-dimension-width-0': '60,5', 'zone-dimension-depth-0': '40', 'zone-dimension-height-0': '35',
      }.entries) {
        await reveal(tester, find.byKey(ValueKey(entry.key)));
        await tester.enterText(find.byKey(ValueKey(entry.key)), entry.value);
      }
      await tapVisible(tester, find.byTooltip('Rosa'));
      expect(store.zones, isEmpty); expect(writes, initialWrites);
      await capture(tester, 'vehicle-zone-$dark');
      await tapVisible(tester, find.byKey(const Key('save-vehicle-layout')));
      expect(find.text('Abrir furgoneta'), findsOneWidget);
      expect(store.zones.single['label'], 'C8'); expect(store.zones.single['name'], 'Centro');
      expect(store.zones.single['target'], 35); expect(store.zones.single['color'], 0xFFE18EAD);
      expect(store.zones.single['dimensionsCm'], {'width': 60.5, 'depth': 40.0, 'height': 35.0});
      expect(store.setup['vehicleLayout']['model'], 'renault-trafic-l2'); expect(writes, initialWrites + 1);
      final reopened = WorkspaceStore(readData: () async => saved, writeData: (_) async {});
      addTearDown(reopened.dispose); await reopened.load();
      expect(reopened.zones.single['dimensionsCm'], store.zones.single['dimensionsCm']);
      expect(reopened.zones.single['name'], 'Centro');
      expect(VehicleReference.fromSetup(reopened.setup).lengthMm, 2937); expect(reopened.setup['completed'], isTrue);
      expect(tester.takeException(), isNull); await tester.pumpWidget(const SizedBox());
    });
    testWidgets('moving resizing and screen changes preserve a separate draft dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = WorkspaceStore(memoryOnly: true)..zones = proposedZones([{'id': 'a'}, {'id': 'b'}, {'id': 'c'}, {'id': 'd'}]);
      addTearDown(store.dispose);
      store.zones.first['dimensionsCm'] = <String, dynamic>{'width': 60, 'depth': 40, 'height': 35};
      final original = Map<String, dynamic>.from(store.zones.first);
      await tester.pumpWidget(app(store, dark: dark)); await open(tester);
      await tapVisible(tester, find.byKey(const Key('view-personalize-space')));
      expect(find.byKey(const Key('space-reference-note')), findsOneWidget);
      expectToolContrast(tester);
      VanPainter painter() => tester.widget<CustomPaint>(find.byKey(const Key('van-layout-paint'))).painter! as VanPainter;
      final preview = tester.getRect(find.byKey(const Key('van-layout-preview')));
      final floor = painter().reference.cargoBounds(preview.size);
      final start = preview.topLeft + floor.topLeft + Offset(floor.width * .18, floor.height * .2);
      await tester.dragFrom(start, const Offset(20, 15)); await tester.pumpAndSettle();
      expect(painter().zones.first['x'], greaterThan(original['x'] as num));
      final moved = Map<String, dynamic>.from(painter().zones.first);
      await tapVisible(tester, find.byKey(const Key('van-tool-resize')));
      expectToolContrast(tester);
      final zone = painter().zones.first;
      final point = preview.topLeft + floor.topLeft + Offset(
        floor.width * ((zone['x'] as num) + (zone['w'] as num) / 2),
        floor.height * ((zone['y'] as num) + (zone['h'] as num) / 2));
      await tester.dragFrom(point, const Offset(25, 15)); await tester.pumpAndSettle();
      expect(painter().zones.first['w'], greaterThan(moved['w'] as num));
      final draftX = painter().zones.first['x'];
      expect(painter().zones.first['dimensionsCm'], original['dimensionsCm']);
      expect(store.zones.first, original);
      await tapVisible(tester, find.byKey(const Key('space-to-zone')));
      expect(find.byKey(const Key('space-reference-note')), findsNothing);
      await tapVisible(tester, find.byKey(const ValueKey('zone-information-0')));
      expect(find.textContaining('Recomendación inicial: 20 paquetes por zona.'), findsOneWidget);
      expect(find.byType(Slider), findsNothing);
      expect(find.byTooltip('Mover a la izquierda'), findsNothing);
      expect(store.zones.first, original);
      await reveal(tester, find.byKey(const ValueKey('zone-name-0')));
      await tester.enterText(find.byKey(const ValueKey('zone-name-0')), 'Borrador');
      await tapVisible(tester, find.byKey(const Key('zone-to-space')));
      expect(painter().zones.first['x'], draftX); expect(painter().zones.first['name'], 'Borrador');
      await tapVisible(tester, find.byKey(const Key('space-to-zone')));
      await tapVisible(tester, find.text('Cancelar edición'));
      expect(store.zones.first, original); expect(store.setup.containsKey('vehicleLayout'), isFalse);
      expect(tester.takeException(), isNull); await tester.pumpWidget(const SizedBox());
    });
    testWidgets('custom color works from both screens and cancel keeps previous color dark=$dark', (tester) async {
      final store = WorkspaceStore(memoryOnly: true)..zones = proposedZones([{'id': 'a'}]);
      addTearDown(store.dispose); final original = Map<String, dynamic>.from(store.zones.first);
      await tester.pumpWidget(app(store, dark: dark)); await open(tester);
      await tapVisible(tester, find.byKey(const Key('customize-vehicle-layout')));
      await tapVisible(tester, find.byKey(const Key('personalize-zone-color')));
      await tester.enterText(find.byKey(const Key('zone-custom-hex')), '#123ABC');
      await tapVisible(tester, find.text('Cancelar'));
      await tapVisible(tester, find.byKey(const Key('personalize-zone-color')));
      expect(tester.widget<TextField>(find.byKey(const Key('zone-custom-hex'))).controller!.text,
        '#${((original['color'] as int) & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}');
      await tester.enterText(find.byKey(const Key('zone-custom-hex')), 'invalid'); await tester.pump();
      expect(tester.widget<FilledButton>(find.byKey(const Key('zone-apply-custom-color'))).onPressed, isNull);
      await tester.enterText(find.byKey(const Key('zone-custom-hex')), '#123ABC');
      await tapVisible(tester, find.byKey(const Key('zone-apply-custom-color')));
      await tapVisible(tester, find.byKey(const Key('zone-to-space')));
      VanPainter painter() => tester.widget<CustomPaint>(find.byKey(const Key('van-layout-paint'))).painter! as VanPainter;
      expect(painter().zones.first['color'], 0xFF123ABC);
      await tapVisible(tester, find.byKey(const Key('space-personalize-color')));
      await tester.enterText(find.byKey(const Key('zone-custom-hex')), '#FEDCBA');
      await tapVisible(tester, find.byKey(const Key('zone-apply-custom-color')));
      expect(painter().zones.first['color'], 0xFFFEDCBA); expect(store.zones.first, original);
      await tapVisible(tester, find.byKey(const Key('space-to-zone')));
      await tapVisible(tester, find.byKey(const Key('save-vehicle-layout')));
      expect(store.zones.first['color'], 0xFFFEDCBA);
      expect(tester.takeException(), isNull); await tester.pumpWidget(const SizedBox());
    });
    testWidgets('two screens remain reachable at 320px enlarged text dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = WorkspaceStore(memoryOnly: true)..zones = proposedZones([{'id': 'a'}, {'id': 'b'}]);
      addTearDown(store.dispose); await tester.pumpWidget(app(store, dark: dark, scale: 1.6)); await open(tester);
      await tapVisible(tester, find.byKey(const Key('view-personalize-space')));
      await tapVisible(tester, find.byKey(const Key('van-tool-resize')));
      await tapVisible(tester, find.byKey(const Key('space-personalize-color')));
      expect(find.byType(ZoneColorPicker), findsOneWidget);
      await tapVisible(tester, find.text('Cancelar'));
      await tapVisible(tester, find.byKey(const Key('space-to-zone')));
      await reveal(tester, find.byKey(const Key('save-vehicle-layout')));
      expect(tester.getRect(find.byKey(const Key('save-vehicle-layout'))).bottom, lessThanOrEqualTo(568));
      expect(tester.takeException(), isNull); await tester.pumpWidget(const SizedBox());
    });
    for (final reference in VehicleReference.presets) {
      testWidgets('shared illustration renders stored model ${reference.id} dark=$dark', (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 850));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final store = WorkspaceStore(memoryOnly: true)..setup = {'vehicleLayout': reference.toJson()}
          ..zones = proposedZones([{'id': 'a'}, {'id': 'b'}, {'id': 'c'}, {'id': 'd'}]);
        addTearDown(store.dispose); await tester.pumpWidget(app(store, dark: dark)); await open(tester);
        await tapVisible(tester, find.byKey(const Key('view-personalize-space')));
        final painter = tester.widget<CustomPaint>(find.byKey(const Key('van-layout-paint'))).painter! as VanPainter;
        expect(painter.reference.id, reference.id); expect(painter.reference.lengthMm, reference.lengthMm);
        expect(painter.zones, hasLength(4));
        final viewport = tester.getSize(find.byKey(const Key('van-layout-preview')));
        final floor = painter.reference.cargoBounds(viewport);
        expect(floor.width / floor.height, closeTo(reference.widthMm / reference.lengthMm, .00001));
        expect(tester.getRect(find.byKey(const Key('space-color-rail'))).right,
          lessThanOrEqualTo(tester.getRect(find.byKey(const Key('van-layout-preview'))).left));
        await capture(tester, 'vehicle-${reference.id}-$dark');
        expect(tester.takeException(), isNull); await tester.pumpWidget(const SizedBox());
      });
    }
  }
  testWidgets('invalid real dimensions and zero maximum never write and valid retry succeeds', (tester) async {
    String? saved; var writes = 0;
    final store = WorkspaceStore(readData: () async => saved, writeData: (value) async { saved = value; writes++; });
    addTearDown(store.dispose); await store.saveZones(proposedZones([{'id': 'a'}]));
    final original = Map<String, dynamic>.from(store.zones.first); final initialWrites = writes;
    await tester.pumpWidget(app(store)); await open(tester);
    await tapVisible(tester, find.byKey(const Key('customize-vehicle-layout')));
    await reveal(tester, find.byKey(const ValueKey('zone-dimension-width-0')));
    await tester.enterText(find.byKey(const ValueKey('zone-dimension-width-0')), '-3');
    await tapVisible(tester, find.byKey(const Key('save-vehicle-layout')));
    expect(writes, initialWrites); expect(store.zones.first, original);
    await reveal(tester, find.byKey(const ValueKey('zone-dimension-width-0')));
    await tester.enterText(find.byKey(const ValueKey('zone-dimension-width-0')), '60');
    await reveal(tester, find.byKey(const ValueKey('zone-target-0')));
    await tester.enterText(find.byKey(const ValueKey('zone-target-0')), '0');
    await tapVisible(tester, find.byKey(const Key('save-vehicle-layout')));
    expect(writes, initialWrites); expect(store.zones.first, original);
    await reveal(tester, find.byKey(const ValueKey('zone-target-0')));
    await tester.enterText(find.byKey(const ValueKey('zone-target-0')), '30');
    await tapVisible(tester, find.byKey(const Key('save-vehicle-layout')));
    expect(writes, initialWrites + 1); expect(store.zones.first['target'], 30);
    expect(store.zones.first['dimensionsCm'], {'width': 60.0});
    expect(tester.takeException(), isNull); await tester.pumpWidget(const SizedBox());
  });
  testWidgets('failed combined save restores model and zones and preserves retry draft', (tester) async {
    String? saved; var fail = false;
    final store = WorkspaceStore(readData: () async => saved, writeData: (value) async {
      if (fail) throw StateError('storage'); saved = value;
    });
    addTearDown(store.dispose); await store.saveZones(proposedZones([{'id': 'a'}]));
    final original = Map<String, dynamic>.from(store.zones.first);
    await tester.pumpWidget(app(store)); await open(tester);
    await tapVisible(tester, find.byKey(const Key('view-personalize-space')));
    await tapVisible(tester, find.byKey(const Key('vehicle-reference')));
    await tester.tap(find.text('Renault Trafic L2H1').last); await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const Key('space-to-zone')));
    fail = true; await tapVisible(tester, find.byKey(const Key('save-vehicle-layout')));
    expect(store.zones.first, original); expect(store.setup.containsKey('vehicleLayout'), isFalse);
    expect(find.byType(VehicleEditor), findsOneWidget);
    fail = false; await tapVisible(tester, find.byKey(const Key('save-vehicle-layout')));
    expect(store.setup['vehicleLayout']['model'], 'renault-trafic-l2');
    expect(tester.takeException(), isNull); await tester.pumpWidget(const SizedBox());
  });
}
