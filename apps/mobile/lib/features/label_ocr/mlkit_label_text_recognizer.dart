import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/painting.dart' show Size;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart'
    as ml;

import 'label_ocr_session.dart';
import 'ocr_text_observation.dart';

class MlKitLabelTextRecognizer implements LabelTextRecognitionPort {
  static const _ocrDiagnostics = bool.fromEnvironment('OCR_DIAGNOSTICS');
  int _diagnosticSamples = 0;
  final _recognizer = ml.TextRecognizer(script: ml.TextRecognitionScript.latin);

  @override
  Future<String> recognize(LabelOcrFrame frame) async =>
      (await recognizeDetailed(frame)).text;

  Future<OcrTextObservation> recognizeDetailed(LabelOcrFrame frame) async {
    final rotation = ml.InputImageRotationValue.fromRawValue(frame.rotation);
    if (frame.width <= 0 || frame.height <= 0 || rotation == null) {
      throw ArgumentError('Unsupported image metadata.');
    }
    final minimumLength = frame.format == LabelFrameFormat.nv21
        ? frame.width * frame.height * 3 ~/ 2
        : frame.bytesPerRow * frame.height;
    if (frame.bytes.length < minimumLength) {
      throw ArgumentError('Incomplete image buffer.');
    }
    final stopwatch = _ocrDiagnostics ? (Stopwatch()..start()) : null;
    final result = await _recognizer.processImage(
      ml.InputImage.fromBytes(
        bytes: frame.bytes,
        metadata: ml.InputImageMetadata(
          size: Size(frame.width.toDouble(), frame.height.toDouble()),
          rotation: rotation,
          format: frame.format == LabelFrameFormat.nv21
              ? ml.InputImageFormat.nv21
              : ml.InputImageFormat.bgra8888,
          bytesPerRow: frame.bytesPerRow,
        ),
      ),
    );
    if (_ocrDiagnostics) {
      _diagnosticSamples++;
      if (_diagnosticSamples <= 3 || _diagnosticSamples % 10 == 0) {
        debugPrint(
          'OCR_NATIVE sample=$_diagnosticSamples '
          'elapsed_ms=${stopwatch!.elapsedMilliseconds}',
        );
      }
    }
    return OcrTextObservation(
      text: result.text,
      lines: [
        for (final block in result.blocks)
          for (final line in block.lines)
            OcrTextLine(
              line.text,
              left: line.boundingBox.left,
              top: line.boundingBox.top,
              right: line.boundingBox.right,
              bottom: line.boundingBox.bottom,
            ),
      ],
    );
  }

  @override
  Future<void> close() => _recognizer.close();
}
