import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/continuous_label_ocr_session.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_ocr_session.dart';

const _label = '''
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

LabelOcrFrame _frame() => LabelOcrFrame(
  bytes: Uint8List.fromList([1, 2, 3, 4, 5, 6]),
  width: 2,
  height: 2,
  bytesPerRow: 2,
  rotation: 0,
  format: LabelFrameFormat.nv21,
);

void main() {
  test(
    'confirms automatically only after two matching complete reads',
    () async {
      final port = _Recognizer(() async => _label);
      final session = ContinuousLabelOcrSession(port);
      addTearDown(session.dispose);
      await session.recognize(_frame());
      expect(session.acceptedCount, 0);
      expect(session.confirmation, isNull);
      await session.recognize(_frame());
      expect(session.acceptedCount, 1);
      expect(session.confirmation?.fields['PAQUETE'], 'SYN-000001');
    },
  );

  test('repeated frames never count the same reference twice', () async {
    final session = ContinuousLabelOcrSession(_Recognizer(() async => _label));
    addTearDown(session.dispose);
    for (var index = 0; index < 8; index++) {
      await session.recognize(_frame());
    }
    expect(session.acceptedCount, 1);
  });

  test(
    'the next label is accepted while the prior confirmation is visible',
    () async {
      var text = _label;
      final session = ContinuousLabelOcrSession(_Recognizer(() async => text));
      addTearDown(session.dispose);
      await session.recognize(_frame());
      await session.recognize(_frame());
      expect(session.confirmation, isNotNull);
      text = _label.replaceAll('SYN-000001', 'SYN-000002');
      await session.recognize(_frame());
      await session.recognize(_frame());
      expect(session.acceptedCount, 2);
      expect(session.confirmation?.fields['PAQUETE'], 'SYN-000002');
    },
  );

  test('incomplete and ambiguous labels are not confirmed', () async {
    var text = _label.replaceAll('CP: 00000\n', '');
    final session = ContinuousLabelOcrSession(_Recognizer(() async => text));
    addTearDown(session.dispose);
    await session.recognize(_frame());
    await session.recognize(_frame());
    expect(session.acceptedCount, 0);
    expect(session.notice, contains('CP'));
    text = _label.replaceAll('OPERADOR: ALFA', 'OPERADOR: ALFA BETA');
    await session.recognize(_frame());
    await session.recognize(_frame());
    expect(session.acceptedCount, 0);
    expect(session.confirmation, isNull);
  });

  test(
    'different consecutive readings do not confirm an unstable candidate',
    () async {
      var text = _label;
      final session = ContinuousLabelOcrSession(_Recognizer(() async => text));
      addTearDown(session.dispose);
      await session.recognize(_frame());
      text = _label.replaceAll('SYN-000001', 'SYN-000002');
      await session.recognize(_frame());
      expect(session.acceptedCount, 0);
      await session.recognize(_frame());
      expect(session.acceptedCount, 1);
      expect(session.confirmation?.fields['PAQUETE'], 'SYN-000002');
    },
  );

  test(
    'clearing invalidates a late read and resets the in-memory batch',
    () async {
      final completer = Completer<String>();
      var text = Future<String>.value(_label);
      final session = ContinuousLabelOcrSession(_Recognizer(() => text));
      addTearDown(session.dispose);
      await session.recognize(_frame());
      await session.recognize(_frame());
      expect(session.acceptedCount, 1);
      text = completer.future;
      final image = _frame();
      final pending = session.recognize(image);
      session.clear();
      completer.complete(_label.replaceAll('SYN-000001', 'SYN-000002'));
      await pending;
      expect(session.acceptedCount, 0);
      expect(session.confirmation, isNull);
      expect(session.isBusy, isFalse);
      expect(image.bytes, everyElement(0));
    },
  );

  testWidgets(
    'confirmation disappears automatically without clearing the count',
    (tester) async {
      final session = ContinuousLabelOcrSession(
        _Recognizer(() async => _label),
      );
      addTearDown(session.dispose);
      await session.recognize(_frame());
      await session.recognize(_frame());
      expect(session.confirmation, isNotNull);
      await tester.pump(const Duration(milliseconds: 1800));
      expect(session.confirmation, isNotNull);
      await tester.pump(const Duration(milliseconds: 201));
      expect(session.confirmation, isNull);
      expect(session.acceptedCount, 1);
    },
  );

  test(
    'disposing during OCR ignores its result and closes the recognizer',
    () async {
      final completer = Completer<String>();
      final port = _Recognizer(() => completer.future);
      final session = ContinuousLabelOcrSession(port);
      final image = _frame();
      final pending = session.recognize(image);
      session.dispose();
      completer.complete(_label);
      await pending;
      await port.closed.future;
      expect(session.acceptedCount, 0);
      expect(session.confirmation, isNull);
      expect(image.bytes, everyElement(0));
    },
  );
}

class _Recognizer implements LabelTextRecognitionPort {
  _Recognizer(this.read);
  final Future<String> Function() read;
  final closed = Completer<void>();

  @override
  Future<String> recognize(LabelOcrFrame frame) => read();

  @override
  Future<void> close() async {
    if (!closed.isCompleted) {
      closed.complete();
    }
  }
}
