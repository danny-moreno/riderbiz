/// Text template for CMR / DHL Parcel Connect domestic delivery labels.
/// Personal values always come from this observation, never a stored example.
abstract final class DhlConnectTextBlock {
  static const name = 'DHL Parcel Connect · bloque de texto';
  static bool hasHeading(List<String> lines) =>
      _header.hasMatch(lines.take(8).join(' '));
  // The routing fragment 2L may be attached to CONNECT by OCR. Do not accept
  // unrelated words such as CONNECTION, CONNECTED or CONNECTOR.
  static final _header = RegExp(
    r'\bDHL\s+PARCEL\s+CONNECT(?:2[L1I]?|[L1I])?\b',
    caseSensitive: false,
  );
  static final _metadata = RegExp(
    r'^(?:TIME|DAY|WEIGH(?:T)?|PIECES?|CREATED|CRENIED|REFERENCE|RELERENCE|REFERENCIA|BILLING(?:\s+NUMBER)?|SHIPMENT(?:\s+(?:NBR|NUMBER))?)\s*(?::|$)',
    caseSensitive: false,
  );
  static final _domestic = RegExp(
    r'^(?:SPAIN|ESPAÑA|ESPANA|ES)$',
    caseSensitive: false,
  );
  static final _foreign = RegExp(
    r'^(?:NETHERLANDS|PA[IÍ]SES BAJOS|FRANCE|FRANCIA|PORTUGAL|GERMANY|DEUTSCHLAND|ALEMANIA|'
    r'ITALY|ITALIA|UNITED KINGDOM|REINO UNIDO|IRELAND|IRLANDA|BELGIUM|BELGICA|BÉLGICA|'
    r'AUSTRIA|DENMARK|DINAMARCA|SWEDEN|SUECIA|NORWAY|NORUEGA|FINLAND|FINLANDIA|'
    r'SWITZERLAND|SUIZA|POLAND|POLONIA|CZECHIA|CZECH REPUBLIC|GREECE|GRECIA|'
    r'ROMANIA|RUMANIA|HUNGARY|HUNGRIA|HUNGRÍA|BULGARIA|CROATIA|CROACIA|CYPRUS|CHIPRE|'
    r'ESTONIA|LATVIA|LETONIA|LITHUANIA|LITUANIA|LUXEMBOURG|LUXEMBURGO|MALTA|'
    r'SLOVAKIA|ESLOVAQUIA|SLOVENIA|ESLOVENIA|ICELAND|ISLANDIA|NL|DE|FR|PT|IT|GB|UK)$',
    caseSensitive: false,
  );
  static final _cornerGlyph = RegExp(r'^[LI|└┌┐┘]$', caseSensitive: false);

  static bool isCornerGlyph(String line) => _cornerGlyph.hasMatch(line);

  static bool _logisticStart(String text) =>
      _metadata.hasMatch(text.toUpperCase().replaceAll('É', 'E')) ||
      RegExp(
        r'^[0-9OQDIl|]+(?:[.,][0-9]+)?\s*(?:KGS?|G)\b',
        caseSensitive: false,
      ).hasMatch(text) ||
      RegExp(r'^\|?\d{4}[-/]\d{2}[-/]\d{2}\b').hasMatch(text) ||
      RegExp(
        r'^(?:\(2L\)|\(J\)|[A-Z]{1,4}\d{5,})',
        caseSensitive: false,
      ).hasMatch(text);

  static bool _validStreet(String street) =>
      street.length >= 6 &&
      street.length <= 120 &&
      RegExp(r'\s').hasMatch(street) &&
      RegExp(r'[0-9]').hasMatch(street) &&
      RegExp(r'[A-Za-zÀ-ÿ]').allMatches(street).length >= 3 &&
      !RegExp(
        r'REFERENCE|REFERENCIA|SHIPMENT|TRACK|BILLING|WEIGHT|CREATED|REMITENTE|DESTINATARIO|HTTPS?://|@',
        caseSensitive: false,
      ).hasMatch(street);
  static bool _validName(String name) =>
      RegExp(r'^[A-Za-zÀ-ÿ][A-Za-zÀ-ÿ .\-]{2,79}$').hasMatch(name) &&
      !RegExp(
        r'REMITENTE|SENDER|SHIPPER|REFERENCE|SHIPMENT|TRACK|BILLING|WEIGHT|CREATED',
        caseSensitive: false,
      ).hasMatch(name);

  static String? extract(List<String> lines, RegExp postal) {
    if (lines.length < 7 || _header.allMatches(lines.join(' ')).length != 1) {
      return null;
    }
    var headerEnd = -1;
    for (var i = 0; i < lines.length && i < 6; i++) {
      final end = (i + 3).clamp(0, lines.length);
      if (!_header.hasMatch(lines.sublist(i, end).join(' '))) continue;
      for (var j = i; j < end; j++) {
        if (_header.hasMatch(lines.sublist(i, j + 1).join(' '))) {
          headerEnd = j;
          break;
        }
      }
      break;
    }
    if (headerEnd < 0) return null;
    final candidates = <String>[];
    for (var country = headerEnd + 4; country < lines.length; country++) {
      if (!_domestic.hasMatch(lines[country])) continue;
      // The country anchors the block. Weight/date/barcode data can close it
      // even when an OCR typo prevents reading a metadata field's heading.
      if (country + 1 < lines.length && !_logisticStart(lines[country + 1])) {
        continue;
      }
      if (lines.skip(country + 1).any(_foreign.hasMatch)) continue;
      // Another postcode + locality below this country can be a second address.
      // Bare routing numbers remain metadata and are not treated as an address.
      if (lines
          .skip(country + 1)
          .any(
            (line) => RegExp(r'^\d{4,6}\s+[A-Za-zÀ-ÿ]{2,}').hasMatch(line),
          )) {
        return null;
      }
      final postalIndex = country - 1;
      final matches = postal.allMatches(lines[postalIndex]).toList();
      if (matches.length != 1 || matches.single.start != 0) continue;
      final city = lines[postalIndex]
          .substring(matches.single.end)
          .trim()
          .replaceAll(RegExp(r'^[,;:\-\s]+|[,;:\-\s]+$'), '');
      if (!RegExp(r'^[A-Za-zÀ-ÿ][A-Za-zÀ-ÿ .\-/]{1,79}$').hasMatch(city)) {
        continue;
      }
      var index = postalIndex - 1, skipped = 0;
      if (index <= headerEnd || !_validStreet(lines[index])) continue;
      final street = lines[index--];
      while (index > headerEnd &&
          _cornerGlyph.hasMatch(lines[index]) &&
          skipped < 2) {
        index--;
        skipped++;
      }
      if (index < headerEnd + 3 || !_validName(lines[index])) continue;
      final name = lines[index];
      candidates.add(
        '$name\n$street\n${lines[postalIndex]}\n${lines[country]}',
      );
      if (candidates.length > 1) return null;
    }
    return candidates.length == 1 ? candidates.single : null;
  }
}
