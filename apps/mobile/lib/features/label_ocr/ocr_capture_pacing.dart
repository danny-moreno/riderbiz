/// Limits submissions without queuing stale frames. Busy frames are dropped
/// by the capture screen before any image buffer is copied.
class OcrCapturePacing {
  const OcrCapturePacing({this.fastCapture = false});

  final bool fastCapture;

  int get minimumIntervalMilliseconds => fastCapture ? 150 : 350;

  int nextSubmissionAt(int submittedAtMilliseconds) =>
      submittedAtMilliseconds + minimumIntervalMilliseconds;
}
