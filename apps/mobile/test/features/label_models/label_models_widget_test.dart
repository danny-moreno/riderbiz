import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_models/label_model.dart';
import 'package:riderbiz_mobile/features/label_models/label_models_screen.dart';

import 'label_models_test.dart' as fixture;

void main() {
  Future<void> openTeacher(
    WidgetTester tester,
    Future<void> Function(LearnedLabelModel) persist, {
    Size screen = const Size(600, 1100),
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TeachLabelScreen(
                    sample: fixture.paper(),
                    persist: persist,
                  ),
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> draw(WidgetTester tester, LabelRegion region) async {
    final box = tester.getRect(
      find.byKey(const ValueKey('label-model-canvas')),
    );
    final gesture = await tester.startGesture(
      Offset(box.left + region.x * box.width, box.top + region.y * box.height),
    );
    await gesture.moveTo(
      Offset(
        box.left + region.right * box.width,
        box.top + region.bottom * box.height,
      ),
    );
    await gesture.up();
    await tester.pump();
  }

  Future<void> mark(WidgetTester tester) async {
    await draw(tester, fixture.bounds);
    for (final key in ['recipient', 'street', 'destination']) {
      await draw(tester, fixture.zones[key]!.inside(fixture.bounds));
    }
  }

  testWidgets(
    'phone viewport gives the image at least 65 percent of screen height',
    (tester) async {
      await openTeacher(tester, (_) async {}, screen: const Size(360, 740));
      final rect = tester.getRect(
        find.byKey(const ValueKey('label-model-canvas')),
      );
      expect(rect.height, greaterThanOrEqualTo(740 * .65));
      expect(find.byType(TextFormField), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Operador y nombre'));
      await tester.pumpAndSettle();
      expect(find.text('Datos del modelo'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'DHL vertical');
      await tester.tap(find.text('Listo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('DHL vertical'), findsOneWidget);
      expect(
        tester.getRect(find.byKey(const ValueKey('label-model-canvas'))).height,
        rect.height,
      );
    },
  );
  testWidgets('two corners select a region without dragging', (tester) async {
    LearnedLabelModel? saved;
    await openTeacher(tester, (model) async {
      saved = model;
    });
    final box = tester.getRect(
      find.byKey(const ValueKey('label-model-canvas')),
    );
    Future<void> corners(LabelRegion r) async {
      await tester.tapAt(
        Offset(box.left + box.width * r.x, box.top + box.height * r.y),
      );
      await tester.pump();
      await tester.tapAt(
        Offset(box.left + box.width * r.right, box.top + box.height * r.bottom),
      );
      await tester.pump();
    }

    await corners(fixture.bounds);
    for (final key in ['recipient', 'street', 'destination']) {
      await corners(fixture.zones[key]!.inside(fixture.bounds));
    }
    await tester.tap(find.text('Guardar modelo'));
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    for (final key in fixture.zones.keys) {
      expect(saved!.regions[key]!.x, closeTo(fixture.zones[key]!.x, .002));
      expect(saved!.regions[key]!.y, closeTo(fixture.zones[key]!.y, .002));
    }
  });
  testWidgets('zoom does not change normalized drawing coordinates', (
    tester,
  ) async {
    LearnedLabelModel? saved;
    await openTeacher(tester, (model) async {
      saved = model;
    });
    await draw(tester, fixture.bounds);
    for (final key in ['recipient', 'street', 'destination']) {
      await tester.tap(find.byTooltip('Ampliar'));
      await tester.pump();
      await draw(tester, fixture.zones[key]!.inside(fixture.bounds));
      await tester.tap(find.byTooltip('Ver etiqueta completa'));
      await tester.pump();
    }
    await tester.tap(find.text('Guardar modelo'));
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    for (final key in fixture.zones.keys) {
      expect(saved!.regions[key]!.x, closeTo(fixture.zones[key]!.x, .002));
      expect(
        saved!.regions[key]!.width,
        closeTo(fixture.zones[key]!.width, .002),
      );
    }
  });
  testWidgets('landscape still exposes save and zoom without overflow', (
    tester,
  ) async {
    await openTeacher(tester, (_) async {}, screen: const Size(740, 360));
    expect(find.text('Guardar modelo'), findsOneWidget);
    expect(find.byTooltip('Ampliar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'saving waits for persistence, blocks back and returns only after success',
    (tester) async {
      final saving = Completer<void>();
      LearnedLabelModel? stored;
      await openTeacher(tester, (m) async {
        stored = m;
        await saving.future;
      });
      await mark(tester);
      await tester.tap(find.text('Guardar modelo'));
      await tester.pump();
      expect(stored, isNotNull);
      expect(find.text('Guardando…'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Enseñar etiqueta'), findsOneWidget);
      saving.complete();
      await tester.pumpAndSettle();
      expect(find.text('Abrir'), findsOneWidget);
      expect(find.text('Enseñar etiqueta'), findsNothing);
    },
  );
  testWidgets('failed persistence keeps drawing and permits retry', (
    tester,
  ) async {
    var fail = true, calls = 0;
    await openTeacher(tester, (m) async {
      calls++;
      if (fail) throw StateError('disk');
    });
    await mark(tester);
    await tester.tap(find.text('Guardar modelo'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'No se pudo guardar. Tus zonas se conservan; vuelve a intentarlo.',
      ),
      findsOneWidget,
    );
    expect(find.text('Enseñar etiqueta'), findsOneWidget);
    expect(calls, 1);
    fail = false;
    await tester.tap(find.text('Guardar modelo'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Abrir'), findsOneWidget);
  });
  testWidgets('delete failure keeps the existing learned model', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LabelModelsScreen(
          models: [fixture.model()],
          persist: (_) async => throw StateError('disk'),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(find.text('Modelo de prueba'), findsOneWidget);
    expect(
      find.text(
        'No se pudo guardar el cambio. Los modelos anteriores se conservan.',
      ),
      findsOneWidget,
    );
  });
}
