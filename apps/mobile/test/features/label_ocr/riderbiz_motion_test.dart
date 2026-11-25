import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_capture_layout.dart';
import 'package:riderbiz_mobile/features/label_ocr/riderbiz_motion.dart';

Widget screen({
  String? reference,
  int count = 0,
  bool reduced = false,
  double textScale = 1,
  String? notice,
  VoidCallback? onFinish,
}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: reduced,
      textScaler: TextScaler.linear(textScale),
    ),
    child: child!,
  ),
  home: Scaffold(
    body: LabelCaptureLayout(
      preview: const ColoredBox(color: Color(0xFF9A9E95)),
      count: count,
      reference: reference,
      operatorName: 'GLS',
      zoneIdentifier: 'A',
      zoneIsSynthetic: true,
      notice: notice,
      onFinish: onFinish ?? () {},
    ),
  ),
);

void main() {
  testWidgets(
    'check drawing follows confirmation and disappears at two seconds',
    (tester) async {
      await tester.pumpWidget(screen(reference: 'SYN-000003', count: 1));
      RiderBizCheckPainter painter() =>
          tester
                  .widget<CustomPaint>(
                    find.byKey(const ValueKey('riderbiz-check-draw')),
                  )
                  .painter!
              as RiderBizCheckPainter;
      expect(painter().progress, 0);
      await tester.pump(const Duration(milliseconds: 100));
      expect(painter().progress, inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(painter().progress, 1);
      expect(find.text('LEÍDO'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1800));
      expect(find.text('LEÍDO'), findsNothing);
      expect(find.text('A'), findsOneWidget);
    },
  );

  testWidgets(
    'reduced motion shows complete check without spatial transitions',
    (tester) async {
      await tester.pumpWidget(
        screen(reference: 'SYN-000003', count: 1, reduced: true),
      );
      final painter =
          tester
                  .widget<CustomPaint>(
                    find.byKey(const ValueKey('riderbiz-check-draw')),
                  )
                  .painter!
              as RiderBizCheckPainter;
      expect(painter.progress, 1);
      expect(
        find.byKey(const ValueKey('riderbiz-feedback-scale')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('label-feedback-fade')), findsNothing);
      expect(find.text('LEÍDO'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('LEÍDO'), findsNothing);
    },
  );

  testWidgets(
    'new reference replaces old feedback before animation completion',
    (tester) async {
      var finished = false;
      await tester.pumpWidget(
        screen(
          reference: 'SYN-000003',
          count: 1,
          onFinish: () => finished = true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpWidget(
        screen(
          reference: 'SYN-000004',
          count: 2,
          onFinish: () => finished = true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 180));
      expect(find.text('SYN-000003 · GLS'), findsNothing);
      expect(find.text('SYN-000004 · GLS'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      await tester.tap(find.text('FINALIZAR LECTURA'));
      expect(finished, isTrue);
    },
  );

  testWidgets(
    'idle capture has no searching window or premature next-label cue',
    (tester) async {
      await tester.pumpWidget(screen(notice: 'Dato pendiente: DESTINATARIO.'));
      expect(find.text('BUSCANDO ETIQUETA'), findsNothing);
      expect(
        find.text('Mantén la etiqueta visible hasta «LEÍDO».'),
        findsNothing,
      );
      expect(find.text('Presenta la siguiente etiqueta.'), findsNothing);
      expect(find.text('FALLO DE LECTURA'), findsNothing);
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpWidget(screen(notice: 'Campo repetido: PAIS.'));
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );

  for (final size in [const Size(320, 568), const Size(844, 390)]) {
    testWidgets('large text fits and finish remains available at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var finished = false;
      await tester.pumpWidget(
        screen(
          reference: 'SYN-000003',
          count: 123,
          textScale: 1.8,
          onFinish: () => finished = true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('FINALIZAR LECTURA'));
      expect(finished, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
