import '../operator_identification/operator_identifier.dart';
import 'label_ocr_session.dart';

class SyntheticOcrConsensusResult {
  const SyntheticOcrConsensusResult({
    required this.draft,
    required this.observations,
    required this.elapsedMilliseconds,
  });

  final SyntheticLabelDraft draft;
  final int observations;
  final int elapsedMilliseconds;
}

/// Requires two consistent observations of every required field within 2 s.
/// Rolling mode renews votes without retaining observations older than 2 s.
/// Each contributing read must already pass the synthetic parser and contain
/// the package reference and an identified operator. No image or raw OCR text
/// is retained here. Contradictions restart the whole candidate.
class SyntheticOcrFieldConsensus {
  SyntheticOcrFieldConsensus({this.rollingWindow = false});

  /// In rolling mode, both votes of every field must be at most 2 s old.
  /// The default preserves the previous fixed-window comparison.
  final bool rollingWindow;
  static final _requiredFields = SyntheticLabelTextParser.fieldNames
      .where((key) => key != 'UNIDAD')
      .toList(growable: false);
  final Map<String, String> _values = {};
  final Map<String, String> _displayValues = {};
  final Map<String, List<int>> _votes = {};
  int? _lastObservedAt;
  int? _startedAt;
  int? _rotation;
  int _observations = 0;

  SyntheticOcrConsensusResult? observe(
    SyntheticLabelDraft? draft, {
    required int nowMilliseconds,
    required int rotation,
  }) {
    final started = _startedAt;
    final lastObserved = _lastObservedAt;
    final expiryAnchor = rollingWindow ? lastObserved : started;
    if (started != null &&
        (nowMilliseconds < (lastObserved ?? started) ||
            nowMilliseconds - (expiryAnchor ?? started) > 2000 ||
            _rotation != rotation)) {
      clear();
    }
    // A missing frame contributes no votes. Expire old votes even during gaps.
    if (rollingWindow) {
      for (final votes in _votes.values) {
        votes.removeWhere((at) => nowMilliseconds - at > 2000);
      }
    }
    if (draft == null) {
      return null;
    }

    final fields = draft.fields;
    final reference = fields['PAQUETE'];
    final operator = fields['OPERADOR'];
    final missing = {
      for (final key in _requiredFields)
        if ((fields[key] ?? '').trim().isEmpty) 'Dato pendiente: $key.',
    };
    // Only missing-field issues may contribute partial observations. Duplicate,
    // ambiguous, unsupported and invalid values invalidate all prior votes.
    if (reference == null ||
        !RegExp(r'^SYN-[0-9]{6}$').hasMatch(reference) ||
        operator == null ||
        operator.trim().isEmpty ||
        draft.operatorIdentification.status !=
            OperatorIdentificationStatus.identified ||
        draft.issues.length != missing.length ||
        !draft.issues.every(missing.contains)) {
      clear();
      return null;
    }

    final incoming = <String, String>{
      for (final key in SyntheticLabelTextParser.fieldNames)
        if ((fields[key] ?? '').trim().isNotEmpty)
          key: _canonical(key, fields[key]!),
    };
    final conflicting = incoming.entries.any(
      (entry) =>
          _values.containsKey(entry.key) && _values[entry.key] != entry.value,
    );
    if (conflicting) {
      clear();
    }
    _startedAt ??= nowMilliseconds;
    _lastObservedAt = nowMilliseconds;
    _rotation = rotation;
    _observations++;
    for (final entry in incoming.entries) {
      _values[entry.key] = entry.value;
      _displayValues.putIfAbsent(
        entry.key,
        () => fields[entry.key]!.trim().replaceAll(RegExp(r'\s+'), ' '),
      );
      final votes = _votes.putIfAbsent(entry.key, () => <int>[]);
      votes.add(nowMilliseconds);
      if (votes.length > 2) {
        votes.removeAt(0);
      }
    }

    if (_requiredFields.any((key) => (_votes[key]?.length ?? 0) < 2)) {
      return null;
    }
    // Once an optional unit is observed, verify it twice as well. Do not
    // silently discard it merely because subsequent frames omit it.
    if (_values.containsKey('UNIDAD') && (_votes['UNIDAD']?.length ?? 0) < 2) {
      return null;
    }
    final result = SyntheticOcrConsensusResult(
      draft: SyntheticLabelDraft(
        fields: _displayValues,
        issues: const [],
        operatorIdentification: draft.operatorIdentification,
      ),
      observations: _observations,
      elapsedMilliseconds: nowMilliseconds - _startedAt!,
    );
    clear();
    return result;
  }

  static String _canonical(String key, String value) {
    final normalized = value
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .toUpperCase();
    return key == 'UNIDAD' ? normalized.replaceAll(' ', '') : normalized;
  }

  void clear() {
    _values.clear();
    _displayValues.clear();
    _votes.clear();
    _startedAt = null;
    _lastObservedAt = null;
    _rotation = null;
    _observations = 0;
  }
}
