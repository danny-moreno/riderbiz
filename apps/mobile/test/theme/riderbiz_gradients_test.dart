import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';
import 'package:riderbiz_mobile/theme/riderbiz_gradient_surfaces.dart';
import 'package:riderbiz_mobile/theme/riderbiz_palette.dart';
import 'package:riderbiz_mobile/theme/riderbiz_gradients.dart';

Future<List<int>> sample(WidgetTester tester, Key key, int x, int y) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  return (await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final offset = (y * image.width + x) * 4;
    final result = List<int>.generate(4, (i) => bytes!.getUint8(offset + i));
    image.dispose();
    return result;
  }))!;
}

void main() {
  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets(
      'gradient buttons retain active and disabled actions $brightness',
      (tester) async {
        var tapped = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: riderBizTheme(brightness: brightness),
            home: Scaffold(
              body: Column(
                children: [
                  FilledButton(
                    onPressed: () => tapped++,
                    child: const Text('Guardar'),
                  ),
                  const FilledButton(
                    onPressed: null,
                    child: Text('No disponible'),
                  ),
                  RepaintBoundary(
                    key: const Key('semantic-button'),
                    child: SizedBox(
                      width: 240,
                      height: 60,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFB3261E),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => tapped++,
                        child: const Text('Incidencia'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Guardar'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('No disponible'));
        await tester.pumpAndSettle();
        expect(tapped, 1);
        final pixel = await sample(
          tester,
          const Key('semantic-button'),
          25,
          25,
        );
        expect(pixel[0], greaterThan(pixel[1] * 2));
        await tester.tap(find.text('Incidencia'));
        await tester.pumpAndSettle();
        expect(tapped, 2);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'outlined cards show opaque tinted gradients and remain tappable in both modes',
    (tester) async {
      var taps = 0;
      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: riderBizTheme(brightness: brightness),
            home: Scaffold(
              body: Center(
                child: RepaintBoundary(
                  key: const Key('gradient-card'),
                  child: SizedBox(
                    width: 240,
                    height: 140,
                    child: RiderBizGradientCard(
                      child: InkWell(
                        onTap: () => taps++,
                        child: const Center(child: Text('Bloque')),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final first = await sample(tester, const Key('gradient-card'), 25, 25);
        final second = await sample(
          tester,
          const Key('gradient-card'),
          210,
          110,
        );
        expect(second, isNot(equals(first)));
        expect(first[3], 255);
        expect(second[3], 255);
        await tester.tap(find.text('Bloque'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(taps, 2);
    },
  );

  testWidgets('transparent surfaces keep their content without an ink fill', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: const Material(
          child: RiderBizGradientSurface(
            color: Colors.transparent,
            child: Text('Mapa visible'),
          ),
        ),
      ),
    );
    expect(find.text('Mapa visible'), findsOneWidget);
    expect(find.byType(Ink), findsNothing);
  });

  testWidgets('dialog and sheet keep their actions on themed gradient surfaces', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: riderBizTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (context) => RiderBizGradientAlertDialog(
                      title: const Text('Confirmar entrega'),
                      content: const Text('Paquete de prueba'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cerrar aviso'),
                        ),
                      ],
                    ),
                  ),
                  child: const Text('Abrir aviso'),
                ),
                TextButton(
                  onPressed: () => showRiderBizGradientBottomSheet<void>(
                    context: context,
                    builder: (context) => SizedBox(
                      height: 120,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cerrar panel'),
                      ),
                    ),
                  ),
                  child: const Text('Abrir panel'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    for (final label in ['aviso', 'panel']) {
      await tester.tap(find.text('Abrir $label'));
      await tester.pumpAndSettle();
      final surface = find.byType(RiderBizGradientSurface);
      expect(surface, findsOneWidget);
      final ink = tester.widget<Ink>(
        find.descendant(of: surface, matching: find.byType(Ink)).first,
      );
      final decoration = ink.decoration! as ShapeDecoration;
      expect(decoration.gradient, isA<LinearGradient>());
      expect((decoration.gradient! as LinearGradient).colors.every((c) => c.a == 1), isTrue);
      await tester.tap(find.text('Cerrar $label'));
      await tester.pumpAndSettle();
      expect(find.byType(RiderBizGradientSurface), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  test('finance text retains contrast at every shared gradient stop', () {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final palette = RiderBizPalette.forBrightness(brightness);
      final colors = brightness == Brightness.dark ? RiderBizColors.dark : RiderBizColors.light;
      for (final gradient in [RiderBizGradients.panel(palette), RiderBizGradients.finance(palette)]) {
        for (final surface in gradient.colors) {
          final a = colors.finance.computeLuminance(), b = surface.computeLuminance();
          expect(a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05),
              greaterThanOrEqualTo(4.5));
        }
      }
    }
  });
}
