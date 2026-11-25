import 'dhl_connect_text_block.dart';
import 'ocr_text_observation.dart';

/// Remove isolated corner glyphs only when their boxes sit outside the delivery
/// text column. A door letter aligned with the address is never discarded.
abstract final class DhlConnectSpatialBlock {
  static String clean(
    OcrTextObservation observation, {
    bool recipientBlock = false,
  }) {
    final raw = observation.text;
    final text = raw
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final lines = observation.lines;
    if (text.length > 160 ||
        text.length != lines.length ||
        !lines.every((l) => l.valid) ||
        !List.generate(
          text.length,
          (i) => text[i] == lines[i].text.trim(),
        ).every((v) => v) ||
        (!recipientBlock && !DhlConnectTextBlock.hasHeading(text))) {
      return raw;
    }
    final countries = <int>[
      for (var i = 1; i < text.length; i++)
        if (RegExp(
              r'^(?:SPAIN|ESPAÑA|ESPANA|ES)$',
              caseSensitive: false,
            ).hasMatch(text[i]) &&
            RegExp(r'^\d{5}\s+[A-Za-zÀ-ÿ]').hasMatch(text[i - 1]))
          i,
    ];
    if (countries.length != 1) return raw;
    final country = countries.single;
    final postal = country - 1;
    final anchors = <OcrTextLine>[lines[postal], lines[country]];
    final candidates = <int>[];
    var substantive = 0;
    // Examine at most two data rows above CP: street then recipient. Do not
    // reach back to sender/header or filter other parts of the label.
    for (var i = postal - 1; i >= 0 && postal - i <= 6; i--) {
      if (DhlConnectTextBlock.isCornerGlyph(text[i])) {
        candidates.add(i);
      } else {
        anchors.add(lines[i]);
        substantive++;
        if (substantive == 2) break;
      }
    }
    if (substantive != 2 || candidates.isEmpty || candidates.length > 2) {
      return raw;
    }
    final heights = anchors.map((l) => l.height).toList()..sort();
    final h = heights[heights.length ~/ 2];
    final left = anchors.map((l) => l.left).reduce((a, b) => a < b ? a : b);
    final right = anchors.map((l) => l.right).reduce((a, b) => a > b ? a : b);
    final top = anchors.map((l) => l.top).reduce((a, b) => a < b ? a : b);
    final bottom = anchors.map((l) => l.bottom).reduce((a, b) => a > b ? a : b);
    // All delivery lines must form one plausible horizontal text column.
    if (anchors.any((l) => (l.left - left).abs() > h * 3) ||
        bottom - top > h * 10 ||
        h <= 0) {
      return raw;
    }
    final remove = candidates.where((i) {
      final l = lines[i];
      final outside =
          (l.left < left - .8 * h && l.right < left + 1.5 * h) ||
          (l.left > right + .8 * h);
      return outside && l.bottom >= top - h && l.top <= bottom + h;
    }).toSet();
    if (remove.isEmpty) return raw;
    return [
      for (var i = 0; i < text.length; i++)
        if (!remove.contains(i)) text[i],
    ].join('\n');
  }
}
