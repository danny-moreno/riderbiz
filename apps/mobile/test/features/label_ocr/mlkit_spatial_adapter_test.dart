
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_ocr_session.dart';
import 'package:riderbiz_mobile/features/label_ocr/mlkit_label_text_recognizer.dart';
import 'package:riderbiz_mobile/features/label_ocr/dhl_connect_spatial_block.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('google_mlkit_text_recognizer');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'one native read retains boxes and raw text through spatial extraction',
    () async {
      const rows = [
        'CMR DHL PARCEL CONNECT',
        'Empresa Remitente',
        'Calle Origen 2',
        'Persona de Prueba',
        'Villava D 01°-D',
        'L',
        '31610 Villava',
        'SPAIN',
        'Timé',
      ];
      final raw = rows.join('\n');
      var reads = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'vision#closeTextRecognizer') return null;
        expect(call.method, 'vision#startTextRecognizer');
        reads++;
        final lines = [
          for (var i = 0; i < rows.length; i++)
            <String, Object>{
              'text': rows[i],
              'elements': <Object>[],
              'recognizedLanguages': <Object>[],
              'points': <Object>[],
              'rect': {
                'left': i == 5 ? 30 : 100,
                'right': i == 5 ? 60 : 400,
                'top': i * 30,
                'bottom': i * 30 + 20,
              },
            },
        ];
        return {
          'text': raw,
          'blocks': [
            {
              'text': raw,
              'recognizedLanguages': <Object>[],
              'points': <Object>[],
              'rect': {'left': 30, 'right': 400, 'top': 0, 'bottom': 300},
              'lines': lines,
            },
          ],
        };
      });
      final recognizer = MlKitLabelTextRecognizer();
      addTearDown(recognizer.close);
      final frame = LabelOcrFrame(
        bytes: Uint8List(600),
        width: 20,
        height: 20,
        bytesPerRow: 20,
        rotation: 90,
        format: LabelFrameFormat.nv21,
      );
      final result = await recognizer.recognizeDetailed(frame);
      expect(reads, 1);
      expect(result.text, raw);
      expect(result.lines[5].left, 30);
      final clean = DhlConnectSpatialBlock.clean(result);
      expect(
        RealLabelProbeParser.parse(clean).fields['DESTINATARIO_CANDIDATO'],
        'Persona de Prueba',
      );
      expect(
        RealLabelProbeParser.parse(clean).fields['DIRECCION'],
        'Villava D 01°-D',
      );
      expect(result.text, contains('\nL\n'));
      expect(reads, 1); // Bounding boxes do not require a second OCR call.
    },
  );
}
