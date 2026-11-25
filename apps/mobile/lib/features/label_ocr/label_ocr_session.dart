import 'dart:async';

import 'package:flutter/foundation.dart';

import '../operator_identification/operator_identifier.dart';

import 'gls_synthetic_label_parser.dart';
import 'synthetic_ocr_gate_diagnostics.dart';

enum LabelFrameFormat { nv21, bgra8888 }

class LabelOcrFrame {
  const LabelOcrFrame({
    required this.bytes,
    required this.width,
    required this.height,
    required this.bytesPerRow,
    required this.rotation,
    required this.format,
  });

  final Uint8List bytes;
  final int width;
  final int height;
  final int bytesPerRow;
  final int rotation;
  final LabelFrameFormat format;

  void clear() => bytes.fillRange(0, bytes.length, 0);
}

abstract interface class LabelTextRecognitionPort {
  Future<String> recognize(LabelOcrFrame frame);
  Future<void> close();
}

class SyntheticLabelDraft {
  SyntheticLabelDraft({
    required Map<String, String> fields,
    required List<String> issues,
    required this.operatorIdentification,
  }) : fields = Map.unmodifiable(fields),
       issues = List.unmodifiable(issues);

  final Map<String, String> fields;
  final List<String> issues;
  final OperatorIdentificationResult operatorIdentification;
}

class SyntheticLabelTextParser {
  const SyntheticLabelTextParser();

  static const fieldNames = [
    'OPERADOR',
    'PAQUETE',
    'DESTINATARIO',
    'DIRECCION',
    'LOCALIDAD',
    'PAIS',
    'CP',
    'UNIDAD',
  ];

  SyntheticLabelDraft parse(String text) {
    const gls = GlsSyntheticLabelTextParser();
    if (gls.supports(text)) {
      final parsed = gls.parse(text);
      final identification = const OperatorIdentifier().identify(
        labelText: parsed.fields['OPERADOR'] ?? '',
        profiles: [
          OperatorLabelProfile(operatorId: 'OP-SYN-GLS', markers: ['GLS']),
        ],
      );
      return SyntheticLabelDraft(
        fields: parsed.fields,
        issues: parsed.issues,
        operatorIdentification: identification,
      );
    }
    return _parseLegacy(text);
  }

  /// Explicit validation route. The default parse method stays strict.
  SyntheticLabelDraft parseForSyntheticValidation(String text) {
    const gls = GlsSyntheticLabelTextParser();
    if (gls.supports(text)) {
      return parse(text);
    }
    GlsSyntheticLabelFields parsed;
    try {
      parsed = gls.parseVisibleFixture(text);
    } on FormatException {
      return parse(text);
    }
    final identification = const OperatorIdentifier().identify(
      labelText: parsed.fields['OPERADOR'] ?? '',
      profiles: [
        OperatorLabelProfile(operatorId: 'OP-SYN-GLS', markers: ['GLS']),
      ],
    );
    return SyntheticLabelDraft(
      fields: parsed.fields,
      issues: parsed.issues,
      operatorIdentification: identification,
    );
  }

  SyntheticLabelDraft _parseLegacy(String text) {
    if (text.length > 8000) {
      throw const FormatException('Synthetic label text exceeded its limit.');
    }
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.length > 64 ||
        lines
                .where((line) => _key(line) == 'RIDERBIZ PRUEBA SINTETICA')
                .length !=
            1) {
      throw const FormatException('A single synthetic test label is required.');
    }
    final fields = <String, String>{};
    final issues = <String>[];
    final duplicates = <String>{};
    for (final line in lines) {
      final separator = line.indexOf(':');
      if (separator < 0) continue;
      final key = _key(line.substring(0, separator));
      if (!fieldNames.contains(key)) continue;
      final value = line.substring(separator + 1).trim();
      if (fields.containsKey(key)) {
        duplicates.add(key);
      } else if (value.isNotEmpty && value.length <= 160) {
        fields[key] = value;
      }
    }
    for (final key in duplicates) {
      fields.remove(key);
      issues.add('Campo repetido: $key. Vuelve a encuadrar una sola etiqueta.');
    }
    for (final key in fieldNames.where((key) => key != 'UNIDAD')) {
      if (!fields.containsKey(key)) issues.add('Dato pendiente: $key.');
    }
    final reference = fields['PAQUETE'];
    if (reference != null && !RegExp(r'^SYN-[0-9]{6}$').hasMatch(reference)) {
      issues.add('Referencia de prueba no reconocida.');
    }
    if (fields['PAIS'] != null && fields['PAIS']!.toUpperCase() != 'ES') {
      issues.add('Esta plantilla de prueba utiliza el país ES.');
    }
    // 00000 is deliberately fictitious. It is not a validated Spanish postcode.
    if (fields['CP'] != null && fields['CP'] != '00000') {
      issues.add('Esta plantilla utiliza el código postal ficticio 00000.');
    }
    final identification = const OperatorIdentifier().identify(
      labelText: fields['OPERADOR'] ?? '',
      profiles: [
        OperatorLabelProfile(operatorId: 'OP-SYN-ALFA', markers: ['ALFA']),
        OperatorLabelProfile(operatorId: 'OP-SYN-BETA', markers: ['BETA']),
      ],
    );
    if (identification.status != OperatorIdentificationStatus.identified) {
      issues.add('Operador pendiente de revisión.');
    }
    return SyntheticLabelDraft(
      fields: fields,
      issues: issues,
      operatorIdentification: identification,
    );
  }

  String _key(String value) => value
      .toUpperCase()
      .replaceAll('Á', 'A')
      .replaceAll('É', 'E')
      .replaceAll('Í', 'I')
      .replaceAll('Ó', 'O')
      .replaceAll('Ú', 'U')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
}

class LabelOcrSession extends ChangeNotifier {
  LabelOcrSession(this._recognizer);

  final LabelTextRecognitionPort _recognizer;
  static const _ocrDiagnostics = bool.fromEnvironment('OCR_DIAGNOSTICS');
  static const _visibleFixtureGate =
      bool.fromEnvironment('ENABLE_SYNTHETIC_OCR') &&
      bool.fromEnvironment('OCR_VISIBLE_FIXTURE_GATE');
  int _diagnosticSamples = 0;
  SyntheticLabelDraft? _draft;
  String? _error;
  bool _busy = false;
  bool _disposed = false;
  int _generation = 0;
  Future<void>? _inFlight;

  SyntheticLabelDraft? get draft => _draft;
  String? get error => _error;
  bool get isBusy => _busy;

  Future<void> recognize(LabelOcrFrame frame) {
    if (_disposed || _busy) {
      frame.clear();
      return Future<void>.value();
    }
    _busy = true;
    _draft = null;
    _error = null;
    notifyListeners();
    final work = _recognize(frame, _generation);
    _inFlight = work;
    return work;
  }

  Future<void> _recognize(LabelOcrFrame frame, int generation) async {
    try {
      final text = await _recognizer.recognize(frame);
      if (_disposed || generation != _generation) return;
      _recordGateDiagnostic(text);
      _draft = _visibleFixtureGate
          ? const SyntheticLabelTextParser().parseForSyntheticValidation(text)
          : const SyntheticLabelTextParser().parse(text);
      _recordReadDiagnostic(
        _draft!.issues.isEmpty ? 'complete' : 'incomplete',
        fields: _draft!.fields.length,
        issues: _draft!.issues.length,
      );
    } on FormatException {
      if (!_disposed && generation == _generation) {
        _recordReadDiagnostic('template');
        _error = 'Encuadra una única etiqueta sintética y vuelve a leer.';
      }
    } catch (_) {
      if (!_disposed && generation == _generation) {
        _recordReadDiagnostic('native_error');
        _error = 'No se pudo reconocer el texto. Inténtalo de nuevo.';
      }
    } finally {
      frame.clear();
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _recordGateDiagnostic(String text) {
    if (!_ocrDiagnostics) {
      return;
    }
    final sample = _diagnosticSamples + 1;
    if (sample <= 3 || sample % 10 == 0) {
      String summary;
      try {
        summary = SyntheticOcrGateDiagnostics.describe(
          text,
          allowVisibleFixtureGate: _visibleFixtureGate,
        );
      } catch (_) {
        summary = 'gate=diagnostic_error';
      }
      debugPrint('OCR_GATE sample=$sample $summary');
    }
  }

  void _recordReadDiagnostic(String status, {int fields = 0, int issues = 0}) {
    if (!_ocrDiagnostics) {
      return;
    }
    _diagnosticSamples++;
    if (_diagnosticSamples <= 3 || _diagnosticSamples % 10 == 0) {
      debugPrint(
        'OCR_PARSE sample=$_diagnosticSamples status=$status '
        'fields=$fields issues=$issues',
      );
    }
  }

  void clear() {
    if (_disposed) return;
    _generation++;
    _draft = null;
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _draft = null;
    _error = null;
    unawaited(_close());
    super.dispose();
  }

  Future<void> _close() async {
    try {
      await _inFlight;
      await _recognizer.close();
    } catch (_) {
      // Never log native errors that might include recognized content.
    }
  }
}
