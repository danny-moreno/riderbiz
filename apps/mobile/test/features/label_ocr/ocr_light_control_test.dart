import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_capture_layout.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_light_control.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_light_policy.dart';

void main() {
  testWidgets(
    'compact round control announces automatic mode without a text pill',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OcrLightControl(
              mode: OcrLightMode.auto,
              isOn: false,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('ocr-light-round-button'))),
        const Size(48, 48),
      );
      expect(
        find.byTooltip('Iluminación: Luz automática, en espera'),
        findsOneWidget,
      );
      expect(find.text('Luz automática'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('ocr-light-control')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CheckedPopupMenuItem<OcrLightMode>>(
              find.widgetWithText(
                CheckedPopupMenuItem<OcrLightMode>,
                'Automática',
              ),
            )
            .checked,
        isTrue,
      );
    },
  );

  testWidgets('all three manual choices are available', (tester) async {
    OcrLightMode? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OcrLightControl(
            mode: OcrLightMode.auto,
            isOn: false,
            onChanged: (mode) => chosen = mode,
          ),
        ),
      ),
    );
    for (final choice in {
      'Encendida': OcrLightMode.on,
      'Apagada': OcrLightMode.off,
      'Automática': OcrLightMode.auto,
    }.entries) {
      await tester.tap(find.byKey(const ValueKey('ocr-light-control')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<OcrLightMode>, choice.key),
      );
      await tester.pumpAndSettle();
      expect(chosen, choice.value);
    }
  });

  testWidgets('unavailable light is explicit and allows retry selection', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OcrLightControl(
            mode: OcrLightMode.auto,
            isOn: false,
            available: false,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    expect(find.byTooltip('Iluminación: Luz no disponible'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ocr-light-control')));
    await tester.pumpAndSettle();
    expect(find.text('Apagada'), findsOneWidget);
  });

  for (final size in [const Size(360, 740), const Size(320, 568)]) {
    testWidgets('finish remains usable with light and large text at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var finished = false;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: size, textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: LabelCaptureLayout(
                preview: const ColoredBox(color: Colors.black),
                count: 2,
                zoneIdentifier: 'A',
                zoneIsSynthetic: true,
                onFinish: () => finished = true,
                onLightModeChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('label-finish-reading')));
      expect(finished, isTrue);
    });
  }
}
