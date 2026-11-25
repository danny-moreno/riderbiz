import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_capture_layout.dart';

Widget _screen({
  String? reference,
  String? error,
  VoidCallback? onFinish,
  double textScale = 1,
  bool reduceMotion = false,
}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(textScale),
      disableAnimations: reduceMotion,
    ),
    child: child!,
  ),
  home: Scaffold(
    body: LabelCaptureLayout(
      preview: const CoverCameraPreview(
        aspectRatio: 3 / 4,
        child: ColoredBox(
          key: ValueKey('test-camera-image'),
          color: Colors.teal,
        ),
      ),
      count: reference == null ? 0 : 1,
      reference: reference,
      operatorName: 'GLS',
      cameraError: error,
      onRetryCamera: () {},
      onFinish: onFinish ?? () {},
    ),
  ),
);

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  for (final size in [
    const Size(390, 844),
    const Size(800, 1280),
    const Size(1280, 800),
  ]) {
    testWidgets('camera covers the entire screen without distortion at $size', (
      tester,
    ) async {
      _size(tester, size);
      await tester.pumpWidget(_screen());
      final viewport = find.byKey(const ValueKey('label-camera-viewport'));
      final before = tester.getRect(viewport);
      expect(before, Rect.fromLTWH(0, 0, size.width, size.height));
      final image = tester.getSize(
        find.byKey(const ValueKey('test-camera-image')),
      );
      expect(image.width / image.height, closeTo(3 / 4, 0.001));
      expect(image.width, greaterThanOrEqualTo(size.width));
      expect(image.height, greaterThanOrEqualTo(size.height));
      await tester.pumpWidget(_screen(reference: 'SYN-000003'));
      await tester.pump(const Duration(milliseconds: 180));
      expect(tester.getRect(viewport), before);
      final button = tester.getRect(
        find.byKey(const ValueKey('label-finish-reading')),
      );
      final feedback = tester.getRect(
        find.byKey(const ValueKey('label-animated-feedback')),
      );
      expect(feedback.bottom, lessThanOrEqualTo(button.top));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('confirmation animates in and out within 2000 milliseconds', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(reference: 'SYN-000003'));
    double opacity() => tester
        .widget<FadeTransition>(
          find.byKey(const ValueKey('label-feedback-fade')),
        )
        .opacity
        .value;
    expect(opacity(), 0);
    await tester.pump(const Duration(milliseconds: 90));
    expect(opacity(), inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 90));
    expect(opacity(), closeTo(1, 0.001));
    await tester.pump(const Duration(milliseconds: 1640));
    expect(opacity(), closeTo(1, 0.001));
    await tester.pump(const Duration(milliseconds: 90));
    expect(opacity(), inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 90));
    expect(find.text('LEÍDO'), findsNothing);
  });

  testWidgets(
    'rebuilds do not replay a notice and the next reference starts immediately',
    (tester) async {
      await tester.pumpWidget(_screen(reference: 'SYN-000003'));
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pumpWidget(_screen(reference: 'SYN-000003'));
      await tester.pump(const Duration(milliseconds: 1000));
      expect(find.text('LEÍDO'), findsNothing);
      await tester.pumpWidget(_screen(reference: 'SYN-000004'));
      await tester.pump(const Duration(milliseconds: 180));
      expect(find.text('SYN-000004 · GLS'), findsOneWidget);
      await tester.pumpWidget(_screen(reference: 'SYN-000005'));
      await tester.pump(const Duration(milliseconds: 180));
      expect(find.text('SYN-000005 · GLS'), findsOneWidget);
      expect(find.text('SYN-000004 · GLS'), findsNothing);
    },
  );

  testWidgets(
    'finish remains usable during animation with large text and an error',
    (tester) async {
      _size(tester, const Size(844, 390));
      var finished = false;
      await tester.pumpWidget(
        _screen(
          error: 'No se pudo abrir la cámara. Revisa el permiso y vuelve a intentarlo.',
          textScale: 1.6,
          onFinish: () => finished = true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 180));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('FINALIZAR LECTURA'));
      expect(finished, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'reduced motion shows a static confirmation for the same duration',
    (tester) async {
      await tester.pumpWidget(
        _screen(reference: 'SYN-000003', reduceMotion: true),
      );
      expect(find.text('LEÍDO'), findsOneWidget);
      expect(find.byKey(const ValueKey('label-feedback-fade')), findsNothing);
      await tester.pump(const Duration(milliseconds: 1800));
      expect(find.text('LEÍDO'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('LEÍDO'), findsNothing);
    },
  );

  testWidgets('an unchanged error fades away without repeated animation', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(error: 'Encuadra una sola etiqueta.'));
    await tester.pump(const Duration(milliseconds: 180));
    expect(find.text('FALLO DE LECTURA'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1820));
    expect(find.text('FALLO DE LECTURA'), findsNothing);
    await tester.pumpWidget(_screen(error: 'Encuadra una sola etiqueta.'));
    await tester.pump(const Duration(milliseconds: 180));
    expect(find.text('FALLO DE LECTURA'), findsNothing);
  });
}
