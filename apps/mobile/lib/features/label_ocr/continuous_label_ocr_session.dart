import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'label_ocr_session.dart';
import 'label_capture_timing.dart';
import 'synthetic_ocr_field_consensus.dart';

class ContinuousLabelOcrSession extends ChangeNotifier {
  ContinuousLabelOcrSession(
    LabelTextRecognitionPort recognizer, {
    this._monotonicMilliseconds,
  }) : _ocr = LabelOcrSession(recognizer);

  final LabelOcrSession _ocr;
  static const _useTemporalFields = bool.fromEnvironment('OCR_TEMPORAL_FIELDS');
  static const _fieldDiagnostics = bool.fromEnvironment('OCR_DIAGNOSTICS');
  final _fieldConsensus = SyntheticOcrFieldConsensus(
    rollingWindow: const bool.fromEnvironment('OCR_FAST_CAPTURE'),
  );
  final int Function()? _monotonicMilliseconds;
  final Stopwatch _candidateClock = Stopwatch()..start();
  int? _candidateStartedAtMilliseconds;
  int? _candidateRotation;
  String? _candidateReference;
  final Set<String> _seenReferences = {};
  SyntheticLabelDraft? _confirmation;
  String? _notice;
  String? _candidateFingerprint;
  int _matchingReads = 0;
  int _generation = 0;
  bool _busy = false;
  bool _disposed = false;
  Timer? _confirmationTimer;

  bool get isBusy => _busy;
  int get acceptedCount => _seenReferences.length;
  SyntheticLabelDraft? get confirmation => _confirmation;
  String? get notice => _notice;

  Future<void> recognize(LabelOcrFrame frame) {
    if (_disposed || _busy) {
      frame.clear();
      return Future<void>.value();
    }
    _busy = true;
    notifyListeners();
    return _read(frame, _generation);
  }

  Future<void> _read(LabelOcrFrame frame, int generation) async {
    try {
      _ocr.clear();
      await _ocr.recognize(frame);
      if (_disposed || generation != _generation) {
        return;
      }
      final draft = _ocr.draft;
      if (_useTemporalFields) {
        _readWithFieldConsensus(draft, frame.rotation);
        return;
      }
      if (_candidateRotation != null && _candidateRotation != frame.rotation) {
        _resetCandidate();
      }
      _expireCandidate();
      if (draft == null) {
        _notice = _ocr.error;
        return;
      }
      final detectedReference = draft.fields['PAQUETE'];
      if (_candidateReference != null &&
          detectedReference != null &&
          detectedReference != _candidateReference) {
        _resetCandidate();
      }
      if (draft.issues.isNotEmpty) {
        _notice = draft.issues.first;
        return;
      }
      _notice = null;
      final reference = draft.fields['PAQUETE']!;
      if (_seenReferences.contains(reference)) {
        _resetCandidate();
        return;
      }
      final fingerprint = jsonEncode([
        for (final key in SyntheticLabelTextParser.fieldNames)
          (draft.fields[key] ?? '')
              .trim()
              .replaceAll(RegExp(r'\s+'), ' ')
              .toUpperCase(),
      ]);
      if (fingerprint == _candidateFingerprint) {
        _matchingReads++;
      } else {
        _candidateFingerprint = fingerprint;
        _matchingReads = 1;
        _candidateStartedAtMilliseconds = _nowMilliseconds;
        _candidateRotation = frame.rotation;
        _candidateReference = reference;
      }
      if (_matchingReads < 2) {
        return;
      }

      _confirmRead(draft);
    } finally {
      _ocr.clear();
      _busy = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  void _readWithFieldConsensus(SyntheticLabelDraft? draft, int rotation) {
    final reference = draft?.fields['PAQUETE'];
    if (reference != null && _seenReferences.contains(reference)) {
      _resetCandidate();
      _notice = null;
      return;
    }
    final result = _fieldConsensus.observe(
      draft,
      nowMilliseconds: _nowMilliseconds,
      rotation: rotation,
    );
    if (draft == null) {
      _notice = _ocr.error;
    } else {
      _notice = draft.issues.isEmpty ? null : draft.issues.first;
    }
    if (result != null) {
      if (_fieldDiagnostics) {
        debugPrint(
          'OCR_FIELD_CONFIRMATION '
          'rolling_window=${_fieldConsensus.rollingWindow} '
          'observations=${result.observations} '
          'eligible_elapsed_ms=${result.elapsedMilliseconds}',
        );
      }
      _confirmRead(result.draft);
    }
  }

  void _confirmRead(SyntheticLabelDraft draft) {
    final reference = draft.fields['PAQUETE']!;
    if (!_seenReferences.add(reference)) {
      return;
    }
    _notice = null;
    _confirmation = draft;
    _resetCandidate();
    _confirmationTimer?.cancel();
    _confirmationTimer = Timer(LabelCaptureTiming.confirmation, () {
      if (_disposed) {
        return;
      }
      _confirmation = null;
      notifyListeners();
    });
  }

  int get _nowMilliseconds =>
      _monotonicMilliseconds?.call() ?? _candidateClock.elapsedMilliseconds;

  void _expireCandidate() {
    final started = _candidateStartedAtMilliseconds;
    final now = _nowMilliseconds;
    if (started != null && (now < started || now - started > 2000)) {
      _resetCandidate();
    }
  }

  void _resetCandidate() {
    _fieldConsensus.clear();
    _candidateStartedAtMilliseconds = null;
    _candidateRotation = null;
    _candidateReference = null;
    _candidateFingerprint = null;
    _matchingReads = 0;
  }

  void clear() {
    if (_disposed) {
      return;
    }
    _generation++;
    _confirmationTimer?.cancel();
    _confirmation = null;
    _notice = null;
    _seenReferences.clear();
    _resetCandidate();
    _ocr.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _confirmationTimer?.cancel();
    _confirmation = null;
    _notice = null;
    _seenReferences.clear();
    _resetCandidate();
    _ocr.dispose();
    super.dispose();
  }
}
