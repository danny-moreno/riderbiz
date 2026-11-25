import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/continuous_label_ocr_session.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_capture_layout.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_ocr_session.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_capture_pacing.dart';
import 'package:riderbiz_mobile/features/label_ocr/synthetic_ocr_field_consensus.dart';

const label = '''
RIDERBIZ PRUEBA SINTETICA
OPERADOR: ALFA
PAQUETE: SYN-000001
DESTINATARIO: PERSONA SINTETICA A
DIRECCION: VIA SINTETICA 12
LOCALIDAD: LOCALIDAD SINTETICA
PAIS: ES
CP: 00000
UNIDAD: 2 A
''';

void main() {
  const parser = SyntheticLabelTextParser();
  final withoutPostcode = label.replaceFirst('CP: 00000\n', '');
  final withoutRecipient = label.replaceFirst(
    'DESTINATARIO: PERSONA SINTETICA A\n',
    '',
  );

  SyntheticOcrConsensusResult? observe(
    SyntheticOcrFieldConsensus consensus,
    String? text,
    int at, {
    int rotation = 0,
  }) => consensus.observe(
    text == null ? null : parser.parse(text),
    nowMilliseconds: at,
    rotation: rotation,
  );

  test(
    'fast pacing permits another submission after 150 ms, legacy after 350',
    () {
      expect(const OcrCapturePacing().nextSubmissionAt(1000), 1350);
      expect(
        const OcrCapturePacing(fastCapture: true).nextSubmissionAt(1000),
        1150,
      );
    },
  );

  test(
    'rolling fields survive a fixed boundary only when all votes are recent',
    () {
      for (final rolling in [false, true]) {
        final consensus = SyntheticOcrFieldConsensus(rollingWindow: rolling);
        expect(observe(consensus, withoutPostcode, 0), isNull);
        expect(observe(consensus, withoutRecipient, 500), isNull);
        expect(observe(consensus, withoutPostcode, 1000), isNull);
        expect(observe(consensus, withoutPostcode, 1800), isNull);
        final result = observe(consensus, withoutRecipient, 2200);
        expect(result != null, rolling);
        if (rolling) {
          expect(result!.draft.fields, parser.parse(label).fields);
          expect(result.elapsedMilliseconds, 2200);
        }
      }
    },
  );

  test(
    'stale field votes cannot combine with a recent complete observation',
    () {
      final consensus = SyntheticOcrFieldConsensus(rollingWindow: true);
      expect(observe(consensus, withoutPostcode, 0), isNull);
      expect(observe(consensus, withoutPostcode, 100), isNull);
      expect(observe(consensus, withoutRecipient, 1000), isNull);
      expect(observe(consensus, withoutRecipient, 2200), isNull);
      // The old recipient votes expired. A new complete read supplies only one.
      expect(observe(consensus, label, 2300), isNull);
      expect(observe(consensus, label, 2400), isNotNull);
    },
  );

  test('inactivity, backwards clock and rotation discard rolling votes', () {
    for (final mode in ['gap', 'backwards', 'rotation']) {
      final consensus = SyntheticOcrFieldConsensus(rollingWindow: true);
      expect(observe(consensus, label, 1000), isNull);
      final at = mode == 'gap'
          ? 3001
          : mode == 'backwards'
          ? 900
          : 1100;
      final rotation = mode == 'rotation' ? 90 : 0;
      expect(observe(consensus, label, at, rotation: rotation), isNull);
      expect(
        observe(consensus, label, at + 150, rotation: rotation),
        isNotNull,
      );
    }
  });

  test(
    'one reference cannot borrow another reference or contradictory data',
    () {
      for (final changed in [
        label.replaceFirst('SYN-000001', 'SYN-000002'),
        label.replaceFirst('VIA SINTETICA 12', 'VIA SINTETICA 34'),
        '${label}DIRECCION: VIA SINTETICA 34\n',
        label.replaceFirst('ALFA', 'ALFA BETA'),
      ]) {
        final consensus = SyntheticOcrFieldConsensus(rollingWindow: true);
        expect(observe(consensus, label, 0), isNull);
        expect(observe(consensus, changed, 150), isNull);
        expect(observe(consensus, label, 300), isNull);
      }
    },
  );

  test('unit votes cannot silently disappear when they expire', () {
    final consensus = SyntheticOcrFieldConsensus(rollingWindow: true);
    final noUnit = label.replaceFirst('UNIDAD: 2 A\n', '');
    expect(observe(consensus, withoutPostcode, 0), isNull);
    expect(observe(consensus, noUnit, 500), isNull);
    expect(observe(consensus, noUnit, 1500), isNull);
    expect(observe(consensus, noUnit, 2200), isNull);
    expect(observe(consensus, label, 2300), isNull);
    expect(observe(consensus, label, 2450), isNotNull);
  });

  test(
    'only one recognition is in flight and busy image buffers are wiped',
    () async {
      final recognizer = _DeferredRecognizer();
      final session = ContinuousLabelOcrSession(recognizer);
      addTearDown(session.dispose);
      final first = _frame();
      final firstWork = session.recognize(first);
      expect(session.isBusy, isTrue);
      final dropped = _frame();
      await session.recognize(dropped);
      expect(recognizer.calls, 1);
      expect(dropped.bytes, everyElement(0));
      session.clear();
      recognizer.pending.complete(label);
      await firstWork;
      expect(first.bytes, everyElement(0));
      expect(session.acceptedCount, 0);
      expect(session.confirmation, isNull);
      expect(session.isBusy, isFalse);
    },
  );

  test('session enables rolling consensus only with both experimental options', () async {
    const fast = bool.fromEnvironment('OCR_FAST_CAPTURE');
    const temporal = bool.fromEnvironment('OCR_TEMPORAL_FIELDS');
    var now = 0;
    final recognizer = _ChangingRecognizer();
    final session = ContinuousLabelOcrSession(
      recognizer,
      monotonicMilliseconds: () => now,
    );
    addTearDown(session.dispose);
    for (final (at, text) in [
      (0, withoutPostcode),
      (500, withoutRecipient),
      (1000, withoutPostcode),
      (1800, withoutPostcode),
      (2200, withoutRecipient),
    ]) {
      now = at;
      recognizer.text = text;
      await session.recognize(_frame());
    }
    expect(session.acceptedCount, fast && temporal ? 1 : 0);
    // Complete reads then verify deduplication and immediate next-package flow.
    for (final reference in ['SYN-000001', 'SYN-000001', 'SYN-000002']) {
      recognizer.text = label.replaceAll('SYN-000001', reference);
      for (var i = 0; i < 2; i++) {
        now += 150;
        await session.recognize(_frame());
      }
    }
    expect(session.acceptedCount, 2);
    expect(session.confirmation!.fields['PAQUETE'], 'SYN-000002');
  });

  for (final missing in [true, false]) {
    testWidgets(
      'idle capture hides searching, partial=$missing, count is preserved',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: LabelCaptureLayout(
                preview: const SizedBox.expand(),
                count: 1,
                onFinish: () {},
                notice: missing ? 'Dato pendiente: DESTINATARIO.' : null,
              ),
            ),
          ),
        );
        expect(find.text('BUSCANDO ETIQUETA'), findsNothing);
        expect(find.text('FALLO DE LECTURA'), findsNothing);
        expect(find.text('1'), findsOneWidget);
      },
    );
  }

  testWidgets('camera errors still use the error feedback', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LabelCaptureLayout(
            preview: const SizedBox.expand(),
            count: 1,
            onFinish: () {},
            cameraError: 'No se pudo abrir la cámara.',
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('FALLO DE LECTURA'), findsOneWidget);
    expect(find.text('BUSCANDO ETIQUETA'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets(
    'success persists through missing frames, then returns to quiet capture',
    (tester) async {
      Widget screen(String? reference) => MaterialApp(
        home: Scaffold(
          body: LabelCaptureLayout(
            preview: const SizedBox.expand(),
            count: 1,
            onFinish: () {},
            reference: reference,
            operatorName: 'ALFA',
            notice: 'Encuadra una única etiqueta sintética y vuelve a leer.',
          ),
        ),
      );
      await tester.pumpWidget(screen('SYN-000001'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('LEÍDO'), findsOneWidget);
      expect(find.text('FALLO DE LECTURA'), findsNothing);
      await tester.pumpWidget(screen(null));
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('LEÍDO'), findsNothing);
      expect(find.text('BUSCANDO ETIQUETA'), findsNothing);
      expect(find.text('FALLO DE LECTURA'), findsNothing);
    },
  );
}

LabelOcrFrame _frame() => LabelOcrFrame(
  bytes: Uint8List.fromList([1, 2, 3, 4, 5, 6]),
  width: 2,
  height: 2,
  bytesPerRow: 2,
  rotation: 0,
  format: LabelFrameFormat.nv21,
);

class _DeferredRecognizer implements LabelTextRecognitionPort {
  final pending = Completer<String>();
  int calls = 0;
  @override
  Future<String> recognize(LabelOcrFrame frame) {
    calls++;
    return pending.future;
  }

  @override
  Future<void> close() async {}
}

class _ChangingRecognizer implements LabelTextRecognitionPort {
  String text = '';
  @override
  Future<String> recognize(LabelOcrFrame frame) async => text;
  @override
  Future<void> close() async {}
}
