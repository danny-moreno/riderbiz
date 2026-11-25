/// One native OCR observation. Coordinates share the native result's space;
/// no assumptions about sensor rotation or the preview are needed here.
class OcrTextLine {
  const OcrTextLine(
    this.text, {
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });
  final String text;
  final double left, top, right, bottom;
  double get height => bottom - top;
  bool get valid =>
      [left, top, right, bottom].every((v) => v.isFinite) &&
      right > left &&
      bottom > top;
}

class OcrTextObservation {
  OcrTextObservation({required this.text, required List<OcrTextLine> lines})
    : lines = List.unmodifiable(lines);
  final String text;
  final List<OcrTextLine> lines;
}
