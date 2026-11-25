import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/continuous_label_ocr_session.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_ocr_session.dart';

const _enabled = bool.fromEnvironment('OCR_TEMPORAL_FIELDS');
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
  final a = _label.replaceFirst('CP: 00000\n', '');
  final b = _label.replaceFirst('DESTINATARIO: PERSONA SINTETICA A\n', '');

  test(
    'field mode confirms partial observations once and advances immediately',
    () async {
      var now = 0;
      final port = _Recognizer(a);
      final session = ContinuousLabelOcrSession(
        port,
        monotonicMilliseconds: () => now,
      );
      addTearDown(session.dispose);
      for (final text in [a, b, a, b]) {
        port.text = text;
        final frame = _frame();
        await session.recognize(frame);
        expect(frame.bytes, everyElement(0));
        now += 300;
      }
      expect(session.acceptedCount, _enabled ? 1 : 0);
      if (_enabled) {
        expect(session.confirmation!.fields['DIRECCION'], 'VIA SINTETICA 12');
      }
      for (final text in [a, b, a, b]) {
        port.text = text;
        await session.recognize(_frame());
        now += 100;
      }
      expect(session.acceptedCount, _enabled ? 1 : 0);
      for (final text in [a, b, a, b]) {
        port.text = text.replaceAll('SYN-000001', 'SYN-000002');
        await session.recognize(_frame());
        now += 100;
      }
      expect(session.acceptedCount, _enabled ? 2 : 0);
      if (_enabled) {
        expect(session.confirmation!.fields['PAQUETE'], 'SYN-000002');
      }
    },
  );

  test(
    'clearing and missing synthetic markers prevent partial confirmation',
    () async {
      var now = 0;
      final port = _Recognizer(a);
      final session = ContinuousLabelOcrSession(
        port,
        monotonicMilliseconds: () => now,
      );
      addTearDown(session.dispose);
      for (final text in [a, b, a]) {
        port.text = text;
        await session.recognize(_frame());
        now += 100;
      }
      session.clear();
      port.text = b;
      await session.recognize(_frame());
      expect(session.acceptedCount, 0);
      session.clear();
      for (final text in [a, b, a, b]) {
        port.text = text.replaceFirst('RIDERBIZ PRUEBA SINTETICA\n', '');
        await session.recognize(_frame());
        now += 100;
      }
      expect(session.acceptedCount, 0);
      expect(session.confirmation, isNull);
    },
  );
}

class _Recognizer implements LabelTextRecognitionPort {
  _Recognizer(this.text);
  String text;
  @override
  Future<String> recognize(LabelOcrFrame frame) async => text;
  @override
  Future<void> close() async {}
}
