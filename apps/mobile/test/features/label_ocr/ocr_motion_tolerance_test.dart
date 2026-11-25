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
  bytes: Uint8List(6),
  width: 2,
  height: 2,
  bytesPerRow: 2,
  rotation: 0,
  format: LabelFrameFormat.nv21,
);

void main() {
  test('a brief unreadable frame between complete matches does not restart recognition', () async {
    var now = 0;
    final port = _Recognizer(_label);
    final session = ContinuousLabelOcrSession(
      port,
      monotonicMilliseconds: () => now,
    );
    addTearDown(session.dispose);
    await session.recognize(_frame());
    now = 500;
    port.text = 'FOTOGRAMA NO LEGIBLE';
    await session.recognize(_frame());
    expect(session.acceptedCount, 0);
    now = 1000;
    port.text = _label;
    await session.recognize(_frame());
    expect(session.acceptedCount, 1);
  });

  test(
    'an incomplete frame of the same reference can recover within the window',
    () async {
      var now = 0;
      final port = _Recognizer(_label);
      final session = ContinuousLabelOcrSession(
        port,
        monotonicMilliseconds: () => now,
      );
      addTearDown(session.dispose);
      await session.recognize(_frame());
      now = 600;
      port.text = _label.replaceFirst('CP: 00000\n', '');
      await session.recognize(_frame());
      expect(session.acceptedCount, 0);
      now = 1400;
      port.text = _label;
      await session.recognize(_frame());
      expect(session.acceptedCount, 1);
    },
  );

  test(
    'a different partial reference invalidates the previous candidate',
    () async {
      final port = _Recognizer(_label);
      final session = ContinuousLabelOcrSession(
        port,
        monotonicMilliseconds: () => 0,
      );
      addTearDown(session.dispose);
      await session.recognize(_frame());
      port.text = _label
          .replaceFirst('SYN-000001', 'SYN-000002')
          .replaceFirst('CP: 00000\n', '');
      await session.recognize(_frame());
      port.text = _label;
      await session.recognize(_frame());
      expect(session.acceptedCount, 0);
      await session.recognize(_frame());
      expect(session.acceptedCount, 1);
    },
  );

  test('expired complete matches cannot confirm an old candidate', () async {
    var now = 0;
    final port = _Recognizer(_label);
    final session = ContinuousLabelOcrSession(
      port,
      monotonicMilliseconds: () => now,
    );
    addTearDown(session.dispose);
    await session.recognize(_frame());
    now = 2001;
    await session.recognize(_frame());
    expect(session.acceptedCount, 0);
    now = 2100;
    await session.recognize(_frame());
    expect(session.acceptedCount, 1);
  });

  test('conflicting complete fields are never merged', () async {
    final port = _Recognizer(_label);
    final session = ContinuousLabelOcrSession(
      port,
      monotonicMilliseconds: () => 0,
    );
    addTearDown(session.dispose);
    await session.recognize(_frame());
    port.text = _label.replaceFirst('VIA SINTETICA 12', 'VIA SINTETICA 34');
    await session.recognize(_frame());
    expect(session.acceptedCount, 0);
    await session.recognize(_frame());
    expect(session.confirmation?.fields['DIRECCION'], 'VIA SINTETICA 34');
    expect(session.acceptedCount, 1);
  });

  test(
    'complementary partial reads never fabricate a complete label',
    () async {
      final port = _Recognizer(_label.replaceFirst('CP: 00000\n', ''));
      final session = ContinuousLabelOcrSession(
        port,
        monotonicMilliseconds: () => 0,
      );
      addTearDown(session.dispose);
      await session.recognize(_frame());
      port.text = _label.replaceFirst(
        'DESTINATARIO: PERSONA SINTETICA A\n',
        '',
      );
      await session.recognize(_frame());
      expect(session.acceptedCount, 0);
      expect(session.confirmation, isNull);
    },
  );

  test('rotation changes invalidate the previous complete match', () async {
    final port = _Recognizer(_label);
    final session = ContinuousLabelOcrSession(
      port,
      monotonicMilliseconds: () => 0,
    );
    addTearDown(session.dispose);
    await session.recognize(_frame());
    LabelOcrFrame rotated() => LabelOcrFrame(
      bytes: Uint8List(6),
      width: 2,
      height: 2,
      bytesPerRow: 2,
      rotation: 90,
      format: LabelFrameFormat.nv21,
    );
    await session.recognize(rotated());
    expect(session.acceptedCount, 0);
    await session.recognize(rotated());
    expect(session.acceptedCount, 1);
  });
}

class _Recognizer implements LabelTextRecognitionPort {
  _Recognizer(this.text);
  String text;
  @override
  Future<String> recognize(LabelOcrFrame frame) async => text;
  @override
  Future<void> close() async {}
}
