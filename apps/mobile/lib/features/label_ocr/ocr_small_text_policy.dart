import 'real_label_probe.dart';

enum OcrSmallTextView { overview, upper, lower, nativeFull }

/// One OCR request per fresh capture. Detail is a recovery path, not a vote
/// made by reprocessing a previously recognized image.
class OcrSmallTextPolicy {
  int _overviews = 0;
  int _nextRegion = 0;
  int? _lastDetailAt;
  int? _lastAt;
  OcrSmallTextView _previous = OcrSmallTextView.overview;

  OcrSmallTextView take({
    required RealLabelProbeDraft? previousDraft,
    required int nowMilliseconds,
  }) {
    if (_lastAt != null && nowMilliseconds < _lastAt!) {
      reset();
    }
    _lastAt = nowMilliseconds;
    // Keep a successful detailed view for fresh confirmations and review.
    if (previousDraft?.hasAddress == true &&
        _previous != OcrSmallTextView.overview) {
      _lastDetailAt = nowMilliseconds;
      return _previous;
    }
    if (previousDraft?.hasAddress == true) {
      _overviews = 0;
      _previous = OcrSmallTextView.overview;
      return _previous;
    }
    final due =
        _lastDetailAt == null || nowMilliseconds - _lastDetailAt! >= 1200;
    if (_overviews >= 2 && due) {
      _lastDetailAt = nowMilliseconds;
      _overviews = 0;
      // Missing street or contradictory addresses require full context.
      if (previousDraft == null ||
          previousDraft.ambiguous ||
          !previousDraft.fields.containsKey('DIRECCION')) {
        _previous = OcrSmallTextView.nativeFull;
      } else {
        _previous = const [
          OcrSmallTextView.upper,
          OcrSmallTextView.lower,
          OcrSmallTextView.nativeFull,
        ][_nextRegion++ % 3];
      }
      return _previous;
    }
    _overviews++;
    _previous = OcrSmallTextView.overview;
    return _previous;
  }

  void reset() {
    _overviews = 0;
    _nextRegion = 0;
    _lastDetailAt = null;
    _lastAt = null;
    _previous = OcrSmallTextView.overview;
  }
}
