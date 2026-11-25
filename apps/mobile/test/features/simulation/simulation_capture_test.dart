import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_capture.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_scenario.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';
import 'package:riderbiz_mobile/theme/riderbiz_palette.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_capture_layout.dart';
import 'package:riderbiz_mobile/features/label_ocr/riderbiz_motion.dart';

void main() {
  testWidgets(
    'synthetic reading confirms once, duplicates stay red and never add parcels',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = WorkspaceStore(memoryOnly: true, isSimulation: true)
        ..jobs = SimulationScenario.workload();
      addTearDown(store.dispose);
      var finished = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: riderBizTheme(),
          home: Scaffold(
            body: SimulationCapture(store: store, onFinished: () => finished++),
          ),
        ),
      );
      expect(find.textContaining('BUSCANDO'), findsNothing);
      await tester.tap(find.text('Simular lectura'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(store.setup['simulationReadIds'], [1]);
      final layout = tester.widget<LabelCaptureLayout>(
        find.byType(LabelCaptureLayout),
      );
      expect(layout.reference, isNotNull);
      expect(layout.repeated, isFalse);
      expect(layout.zoneIdentifier, 'A1');
      expect(find.text('LEÍDO'), findsOneWidget);
      final positive =
          tester
                  .widget<DecoratedBox>(
                    find.byKey(const ValueKey('label-animated-feedback')),
                  )
                  .decoration
              as BoxDecoration;
      expect(
        (positive.gradient! as LinearGradient).colors.first,
        RiderBizColors.light.delivered,
      );
      await tester.tap(find.text('Repetir último paquete'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Paquete ya leído'), findsOneWidget);
      final repeated =
          tester
                  .widget<DecoratedBox>(
                    find.byKey(const ValueKey('label-animated-feedback')),
                  )
                  .decoration
              as BoxDecoration;
      expect(
        (repeated.gradient! as LinearGradient).colors.first,
        RiderBizMotion.error,
      );
      expect(store.setup['simulationReadIds'], [1]);
      expect(store.jobs, hasLength(50));
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.byKey(const ValueKey('label-finish-reading')));
      expect(finished, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
