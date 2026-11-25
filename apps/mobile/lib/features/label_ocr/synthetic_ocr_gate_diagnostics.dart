import 'gls_synthetic_label_parser.dart';

/// Optional local counters. Never returns OCR text or field values.
abstract final class SyntheticOcrGateDiagnostics {
  static String describe(String text, {bool allowVisibleFixtureGate = false}) {
    if (text.length > 8000) {
      return 'gate=text_limit chars=${text.length}';
    }
    final normalized = _normalize(text);
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map(_normalize)
        .where((line) => line.isNotEmpty)
        .toList();
    const parser = GlsSyntheticLabelTextParser();
    final glsMarker = parser.supports(text);
    final legacyMarkers = lines
        .where((line) => line == 'RIDERBIZ PRUEBA SINTETICA')
        .length;

    String gate;
    if (lines.isEmpty) {
      gate = 'empty';
    } else if (lines.length > 64) {
      gate = 'line_limit';
    } else if (glsMarker) {
      try {
        final draft = parser.parse(text);
        gate = draft.issues.isEmpty ? 'gls_valid' : 'gls_incomplete';
      } on FormatException {
        gate = 'gls_structure';
      }
    } else if (allowVisibleFixtureGate && _completeVisibleFixture(text)) {
      gate = 'visible_fixture_valid';
    } else if (legacyMarkers == 1) {
      gate = 'legacy_selected';
    } else if (legacyMarkers > 1) {
      gate = 'legacy_multiple';
    } else {
      gate = 'marker_missing';
    }

    int matchingLines(String pattern) =>
        lines.where(RegExp(pattern).hasMatch).length;
    const markerWords = [
      'FORMATO',
      'DE',
      'PRUEBA',
      'SIN',
      'VALIDEZ',
      'PARA',
      'ENVIOS',
    ];
    final markerWordHits = markerWords
        .where((word) => RegExp('\\b$word\\b').hasMatch(normalized))
        .length;

    // Counters below describe matches to the existing fixture patterns only.
    // They do not supply fields to the parser or authorize confirmation.
    return 'gate=$gate chars=${text.length} lines=${lines.length} '
        'gls_marker=$glsMarker marker_words=$markerWordHits '
        'visible_fixture_gate=$allowVisibleFixtureGate '
        'legacy_markers=$legacyMarkers '
        'gls_tokens=${RegExp(r'\bGLS\b').allMatches(normalized).length} '
        'operator_lines=${matchingLines(r'^GLS(?:\s+SYN-[0-9]{6})?$')} '
        'reference_lines=${matchingLines(r'^(?:GLS\s+)?SYN-[0-9]{6}$')} '
        'recipient_lines=${matchingLines(r'^(?:[0-9]{2}/[0-9]{2}/[0-9]{4}\s+)?PERSONA SINTETICA [A-Z][A-Z0-9 ]{0,39}$')} '
        'street_lines=${matchingLines(r'^VIA SINTETICA [0-9]{1,4}(?: [A-Z])?$')} '
        'destination_lines=${matchingLines(r'^[0-9]{5}\s+LOCALIDAD SINTETICA$')} '
        'country_lines=${matchingLines(r'^ES$')}';
  }

  static bool _completeVisibleFixture(String text) {
    try {
      const GlsSyntheticLabelTextParser().parseVisibleFixture(text);
      return true;
    } on FormatException {
      return false;
    }
  }

  static String _normalize(String value) => value
      .toUpperCase()
      .replaceAll(RegExp(r'[‐‑‒–—−]'), '-')
      .replaceAll('Á', 'A')
      .replaceAll('É', 'E')
      .replaceAll('Í', 'I')
      .replaceAll('Ó', 'O')
      .replaceAll('Ú', 'U')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
}
