import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_capture_layout.dart';

Widget _screen({
  String? reference = 'SYN-000003',
  String? zone,
  bool synthetic = false,
  VoidCallback? onFinish,
}) => MaterialApp(
  home: Scaffold(
    body: LabelCaptureLayout(
      preview: const SizedBox.expand(),
      count: reference == null ? 0 : 1,
      reference: reference,
      operatorName: 'GLS',
      zoneIdentifier: zone,
      zoneIsSynthetic: synthetic,
      onFinish: onFinish ?? () {},
    ),
  ),
);

void main() {
  testWidgets('zone badge is square at the top right over the full camera', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_screen(zone: 'A', synthetic: true));
    await tester.pump(const Duration(milliseconds: 200));
    final rect = tester.getRect(
      find.byKey(const ValueKey('label-zone-badge-surface')),
    );
    expect(rect.width, closeTo(rect.height, 0.001));
    expect(rect.right, closeTo(374, 0.001));
    expect(rect.top, closeTo(16, 0.001));
    expect(find.text('A'), findsOneWidget);
    expect(find.text('PRUEBA'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('label-camera-viewport'))),
      const Size(390, 844),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('zone stays for five seconds after the reading notice clears', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(zone: 'A'));
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpWidget(_screen(reference: null, zone: 'A'));
    expect(find.text('LEÍDO'), findsNothing);
    expect(find.text('A'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2999));
    expect(find.text('A'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    expect(
      find.byKey(const ValueKey('label-zone-badge-surface')),
      findsNothing,
    );
  });

  testWidgets(
    'the next confirmed zone replaces the previous square immediately',
    (tester) async {
      await tester.pumpWidget(_screen(zone: 'A'));
      await tester.pump(const Duration(milliseconds: 4000));
      await tester.pumpWidget(_screen(reference: 'SYN-000004', zone: 'B'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('B'), findsOneWidget);
      expect(find.text('A'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1000));
      expect(find.text('B'), findsOneWidget);
    },
  );

  testWidgets('a missing assignment never invents a zone identifier', (
    tester,
  ) async {
    await tester.pumpWidget(_screen());
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('SIN\nASIGNAR'), findsOneWidget);
    expect(find.text('PRUEBA'), findsNothing);
    expect(find.text('A'), findsNothing);
  });

  testWidgets(
    'rebuilding does not extend the badge and finish remains usable',
    (tester) async {
      var finished = false;
      await tester.pumpWidget(
        _screen(zone: 'A', onFinish: () => finished = true),
      );
      await tester.pump(const Duration(milliseconds: 4000));
      await tester.pumpWidget(
        _screen(zone: 'A', onFinish: () => finished = true),
      );
      await tester.pump(const Duration(milliseconds: 1000));
      expect(
        find.byKey(const ValueKey('label-zone-badge-surface')),
        findsNothing,
      );
      await tester.tap(find.text('FINALIZAR LECTURA'));
      expect(finished, isTrue);
    },
  );
}
