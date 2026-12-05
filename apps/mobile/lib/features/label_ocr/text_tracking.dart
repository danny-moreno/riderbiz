import 'dart:ui' show Rect;

import '../label_models/label_model.dart';
import '../operator_identification/operator_evidence.dart';
import 'ocr_text_observation.dart';

/// Visual tracking of the reading (Danny, 01/12/2026): thin outlines drawn
/// over the label's own text while it is read, like Spoke, but without
/// covering the reading box and without any extra OCR pass: the positions
/// come from the lines each frame already gives. Only where the text is is
/// kept, never what it says (no names, no addresses in memory or logs).
enum TextMarkKind { street, place, operator }

class TextMark {
  const TextMark(this.kind, this.rect, {this.frame = 0});
  final TextMarkKind kind;

  /// Camera frame the text was read on (see BoxMotionTracker).
  final int frame;
  TextMark at(int frame) => TextMark(kind, rect, frame: frame);

  /// Normalized to the upright camera frame (0..1), the space of the guide
  /// region, so it maps onto the preview like the reading box itself.
  final Rect rect;
}

final _postcode = RegExp(r'(?<!\d)\d{5}(?!\d)');
final _letters = RegExp(r'[A-ZÑÁÉÍÓÚÜ]{3,}', caseSensitive: false);
final _digit = RegExp(r'\d');
/// Amazon reference rows and long tracking numbers: not a street.
final _reference = RegExp(r'^(?:[A-Z]{2}\s*\d{6,}|\d{8,}|[A-Z0-9]{12,})(?:\s+\d{4})?$', caseSensitive: false);

/// Upright size of an image of [width]x[height] turned by [rotation].
({double w, double h}) uprightSize(int width, int height, int rotation) =>
    rotation == 90 || rotation == 270
        ? (w: height.toDouble(), h: width.toDouble())
        : (w: width.toDouble(), h: height.toDouble());

/// Marks of the recipient crop: one postcode/locality line (the last line
/// with a postcode) and one street line (the nearest line above it with
/// letters and a number). Name lines and reference codes are never marked.
List<TextMark> addressMarks(OcrTextObservation address,
    {required LabelRegion region, required double width, required double height}) {
  if (width <= 0 || height <= 0 || address.lines.length > 60) return const [];
  final lines = address.lines.where((l) => l.valid).toList()
    ..sort((a, b) => a.top.compareTo(b.top));
  final placeIndex = lines.lastIndexWhere((l) => _postcode.hasMatch(l.text) && _letters.hasMatch(l.text));
  final fallbackPlace = placeIndex >= 0 ? placeIndex : lines.lastIndexWhere((l) => _postcode.hasMatch(l.text));
  // GLS prints the recipient block without a postcode: the street is then
  // the last line with letters and a number.
  OcrTextLine? street;
  for (var i = (fallbackPlace < 0 ? lines.length : fallbackPlace) - 1; i >= 0; i--) {
    final t = lines[i].text;
    if (_letters.hasMatch(t) && _digit.hasMatch(t) && !_reference.hasMatch(t.trim())) {
      street = lines[i];
      break;
    }
  }
  Rect map(OcrTextLine l) => Rect.fromLTRB(
        region.x + (l.left / width).clamp(0.0, 1.0) * region.width,
        region.y + (l.top / height).clamp(0.0, 1.0) * region.height,
        region.x + (l.right / width).clamp(0.0, 1.0) * region.width,
        region.y + (l.bottom / height).clamp(0.0, 1.0) * region.height,
      );
  return [
    if (street != null) TextMark(TextMarkKind.street, map(street)),
    if (fallbackPlace >= 0) TextMark(TextMarkKind.place, map(lines[fallbackPlace])),
  ];
}

/// Marks of the carrier's name or logo among the lines of the label being
/// read (never those of a label beside it).
List<TextMark> operatorMarks(Iterable<OcrTextLine> sameLabel,
    {required double width, required double height}) {
  if (width <= 0 || height <= 0) return const [];
  return [
    for (final l in sameLabel)
      if (l.valid && l.text.length <= 80 && OperatorEvidenceResolver.textBrands(l.text).isNotEmpty)
        TextMark(TextMarkKind.operator, Rect.fromLTRB(
          (l.left / width).clamp(0.0, 1.0), (l.top / height).clamp(0.0, 1.0),
          (l.right / width).clamp(0.0, 1.0), (l.bottom / height).clamp(0.0, 1.0))),
  ];
}
