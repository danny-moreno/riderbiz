class GlsSyntheticLabelFields {
  GlsSyntheticLabelFields(Map<String, String> fields, List<String> issues)
    : fields = Map.unmodifiable(fields),
      issues = List.unmodifiable(issues);

  final Map<String, String> fields;
  final List<String> issues;
}

/// A controlled fixture reader, not a general GLS label parser.
/// No classification code, sender field or service name defines a destination.
class GlsSyntheticLabelTextParser {
  const GlsSyntheticLabelTextParser();

  static final _markerPattern = RegExp(
    r'\bFORMATO DE PRUEBA(?:\s*-\s*|\s+)SIN VALIDEZ PARA ENVIOS\b',
  );

  bool supports(String text) =>
      text.length <= 8000 && _markerPattern.hasMatch(_normalize(text));

  GlsSyntheticLabelFields parse(String text) =>
      _parse(text, requirePrintMarker: true);

  /// Alternative authorization for controlled synthetic validation only.
  /// All required fields must be observed in this frame, without issues.
  /// No value is filled from fixtures or inferred from the package reference.
  GlsSyntheticLabelFields parseVisibleFixture(String text) {
    final result = _parse(text, requirePrintMarker: false);
    if (result.issues.isNotEmpty ||
        result.fields['CP'] != '00000' ||
        result.fields['LOCALIDAD'] != 'LOCALIDAD SINTETICA' ||
        result.fields['PAIS'] != 'ES') {
      throw const FormatException('Complete synthetic fields are required.');
    }
    return result;
  }

  GlsSyntheticLabelFields _parse(
    String text, {
    required bool requirePrintMarker,
  }) {
    if (text.length > 8000) {
      throw const FormatException('Synthetic GLS text exceeded its limit.');
    }
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map(_normalize)
        .where((line) => line.isNotEmpty)
        .toList();
    final operator = RegExp(r'^GLS(?:\s+SYN-[0-9]{6})?$');
    final markerCount = _markerPattern.allMatches(_normalize(text)).length;
    if (lines.length > 64 ||
        (requirePrintMarker ? markerCount != 1 : markerCount > 1) ||
        lines.contains('RIDERBIZ PRUEBA SINTETICA') ||
        lines.where(operator.hasMatch).length != 1) {
      throw const FormatException(
        'A single synthetic GLS fixture is required.',
      );
    }

    final fields = <String, String>{'OPERADOR': 'GLS'};
    final issues = <String>[];

    void extract(
      String key,
      RegExp pattern, {
      int group = 1,
      bool isRequired = true,
    }) {
      final matches = <RegExpMatch>[];
      for (final line in lines) {
        final match = pattern.firstMatch(line);
        if (match != null) {
          matches.add(match);
        }
      }
      if (matches.length == 1) {
        fields[key] = matches.single.group(group)!;
      } else if (matches.length > 1) {
        issues.add('Campo repetido: $key. Encuadra una sola etiqueta.');
      } else if (isRequired) {
        issues.add('Dato pendiente: $key.');
      }
    }

    extract('PAQUETE', RegExp(r'^(?:GLS\s+)?(SYN-[0-9]{6})$'));
    extract(
      'DESTINATARIO',
      RegExp(
        r'^(?:[0-9]{2}/[0-9]{2}/[0-9]{4}\s+)?(PERSONA SINTETICA [A-Z][A-Z0-9 ]{0,39})$',
      ),
    );
    extract('DIRECCION', RegExp(r'^(VIA SINTETICA [0-9]{1,4}(?: [A-Z])?)$'));
    extract(
      'UNIDAD',
      RegExp(r'^UNIDAD:\s*([0-9]{1,3}(?:\s*[A-Z])?)$'),
      isRequired: false,
    );
    final destination = RegExp(r'^([0-9]{5})\s+(LOCALIDAD SINTETICA)$');
    extract('CP', destination);
    extract('LOCALIDAD', destination, group: 2);
    extract('PAIS', RegExp(r'^(ES)$'));
    if (fields['CP'] != null && fields['CP'] != '00000') {
      issues.add('Esta muestra utiliza el codigo postal ficticio 00000.');
    }
    return GlsSyntheticLabelFields(fields, issues);
  }

  String _normalize(String value) => value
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
