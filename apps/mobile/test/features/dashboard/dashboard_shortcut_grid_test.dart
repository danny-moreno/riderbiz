import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/dashboard/dashboard_shortcut_grid.dart';
import 'package:riderbiz_mobile/features/dashboard/dashboard_work_actions.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_components.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';
import 'package:riderbiz_mobile/theme/riderbiz_palette.dart';

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Poppins');
    for (final name in [
      'Poppins-Regular.ttf',
      'Poppins-SemiBold.ttf',
      'Poppins-Bold.ttf',
    ]) {
      fonts.addFont(rootBundle.load('assets/fonts/$name'));
    }
    await fonts.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final width in [320.0, 360.0, 390.0, 600.0, 1000.0]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 1.6, 2.0]) {
        testWidgets(
          'shortcuts are equal and readable at width=$width dark=$dark scale=$scale',
          (tester) async {
            await tester.binding.setSurfaceSize(Size(width, 1000));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final ids = WorkspaceStore.defaultShortcuts;
            String? selected;
            await tester.pumpWidget(
              RepaintBoundary(
                key: const Key('shortcut-review'),
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: riderBizTheme(
                    brightness: dark ? Brightness.dark : Brightness.light,
                  ),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: Scaffold(
                    body: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: WorkPanel(
                        panelKey: const Key('module-quick'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            workHeading('A mano, en tu jornada'),
                            DashboardShortcutGrid(
                              shortcuts: [
                                for (final id in ids)
                                  DashboardShortcut(
                                    id,
                                    switch (id) {
                                      'scanner' => 'Escáner',
                                      'deliveries' => 'Jornada',
                                      _ => shortcutLabels[id]!,
                                    },
                                    Icons.local_shipping_outlined,
                                  ),
                              ],
                              onSelected: (id) => selected = id,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final rects = [
              for (final id in ids)
                tester.getRect(find.byKey(ValueKey('quick-shortcut-$id'))),
            ];
            if (scale == 1.0) {
              for (final rect in rects) {
                expect(rect.top, rects.first.top);
              }
            }
            if (width == 320 && scale == 2.0) {
              expect(rects[2].top, greaterThan(rects[0].bottom));
            }
            for (final rect in rects) {
              expect(rect.width, closeTo(rects.first.width, .01));
              expect(rect.height, closeTo(rects.first.height, .01));
              expect(rect.width, greaterThanOrEqualTo(48));
              expect(rect.height, greaterThanOrEqualTo(48));
            }
            for (var i = 0; i < ids.length; i++) {
              final button = find.byKey(ValueKey('quick-shortcut-${ids[i]}'));
              final bounds = tester.getRect(button);
              final textBounds = tester.getRect(
                find.descendant(
                  of: button,
                  matching: find.text(switch (ids[i]) {
                    'scanner' => 'Escáner',
                    'deliveries' => 'Jornada',
                    'profile' => 'Mi perfil',
                    'admin' => 'Mi cuenta',
                    _ => shortcutLabels[ids[i]]!,
                  }),
                ),
              );
              expect(textBounds.bottom, lessThanOrEqualTo(bounds.bottom - 10));
              expect(textBounds.left, greaterThanOrEqualTo(bounds.left + 2));
              expect(textBounds.right, lessThanOrEqualTo(bounds.right - 2));
              final labelFinder = find.descendant(
                of: button,
                matching: find.byType(Text),
              );
              final label = tester.widget<Text>(labelFinder);
              // Text with semanticsLabel has an accessibility wrapper. Measure
              // its RichText descendant instead of casting that wrapper.
              final richText = find.descendant(
                of: labelFinder,
                matching: find.byType(RichText),
              );
              expect(richText, findsOneWidget);
              final paragraph = tester.renderObject<RenderParagraph>(richText);
              expect(paragraph.didExceedMaxLines, isFalse);
              expect(label.maxLines, isNull);
              if (ids[i] == 'profile' || ids[i] == 'admin') {
                expect(label.semanticsLabel, shortcutLabels[ids[i]]);
              }
              expect(label.overflow, isNot(TextOverflow.ellipsis));
              for (final word in label.data!.split(RegExp(r'\s+'))) {
                final painter = TextPainter(
                  text: TextSpan(text: word, style: label.style),
                  textDirection: TextDirection.ltr,
                  textScaler: TextScaler.linear(scale),
                )..layout();
                expect(painter.width, lessThanOrEqualTo(textBounds.width + .01));
                painter.dispose();
              }
              final style = tester.widget<OutlinedButton>(button).style!;
              final background = style.backgroundColor!.resolve({})!,
                  foreground = style.foregroundColor!.resolve({})!;
              final a = background.computeLuminance(),
                  b = foreground.computeLuminance();
              expect(
                (math.max(a, b) + .05) / (math.min(a, b) + .05),
                greaterThanOrEqualTo(4.5),
              );
              await tester.ensureVisible(button);
              await tester.tap(button);
              await tester.pumpAndSettle();
              expect(selected, ids[i]);
            }
            expect(tester.takeException(), isNull);
            const folder = String.fromEnvironment('VISUAL_REVIEW_DIR');
            if (folder.isNotEmpty && width == 390 && scale == 1) {
              final boundary = tester.renderObject<RenderRepaintBoundary>(
                find.byKey(const Key('shortcut-review')),
              );
              await tester.runAsync(() async {
                final image = await boundary.toImage(pixelRatio: 1.5);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                await Directory(folder).create(recursive: true);
                await File('$folder/dashboard-shortcuts-$dark.png')
                    .writeAsBytes(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
            await tester.pumpWidget(const SizedBox());
          },
        );
      }
    }
  }
  for (final dark in [false, true]) {
    for (final scale in [1.0, 1.6, 2.0]) {
      testWidgets(
        'work actions keep equal widths, a gap and working callbacks dark=$dark scale=$scale',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(320, 700));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          var read = false, continued = false;
          await tester.pumpWidget(
            MaterialApp(
              theme: riderBizTheme(
                brightness: dark ? Brightness.dark : Brightness.light,
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(38),
                  child: Column(
                    children: [
                      DashboardRouteButton(onPressed: () => continued = true),
                      const SizedBox(height: 12),
                      DashboardScannerButton(onPressed: () => read = true),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final readButton = find.byKey(const Key('dashboard-read-packages'));
          final continueButton = find.byKey(
            const Key('dashboard-continue-work'),
          );
          expect(tester.widget(readButton), isA<OutlinedButton>());
          expect(tester.widget(continueButton), isA<FilledButton>());
          final theme = Theme.of(tester.element(continueButton));
          final colors = RiderBizColors.of(tester.element(continueButton));
          final primary = theme.filledButtonTheme.style!;
          const rest = <WidgetState>{};
          expect(primary.backgroundColor!.resolve(rest), RiderBizPalette.volt);
          expect(primary.foregroundColor!.resolve(rest), RiderBizPalette.midnight);
          expect(primary.side!.resolve(rest), BorderSide.none);
          expect(
            primary.side!.resolve({WidgetState.focused}),
            BorderSide(color: colors.focus, width: 2),
          );
          for (final state in [WidgetState.pressed, WidgetState.disabled]) {
            expect(primary.backgroundColor!.resolve({state}), isNot(RiderBizPalette.volt));
          }
          expect(
            theme.outlinedButtonTheme.style!.side!.resolve(rest)!.color,
            colors.outline,
          );
          final a = tester.getRect(readButton),
              b = tester.getRect(continueButton);
          expect(a.width, b.width);
          expect(a.left, b.left);
          expect(a.top - b.bottom, closeTo(12, .01));
          expect(
            tester.getRect(find.text('Escanear paquete')).bottom,
            lessThanOrEqualTo(a.bottom - 8),
          );
          expect(
            tester.getRect(find.text('Continuar ruta')).bottom,
            lessThanOrEqualTo(b.bottom - 8),
          );
          await tester.tap(readButton);
          await tester.tap(continueButton);
          expect(read && continued, isTrue);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
