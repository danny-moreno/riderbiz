import '../postal/address_pattern.dart';
import '../postal/postal_resolver.dart';
import 'dhl_connect_text_block.dart';

/// Candidates for manual review. Postal proposals preserve their provenance.
class RealLabelProbeDraft {
  RealLabelProbeDraft({
    required this.rawText,
    required Map<String, String> fields,
    required this.ambiguous,
    this.postalResolution = const PostalResolution(),
    this.textLayoutName,
  }) : fields = Map.unmodifiable(fields);
  final String rawText;
  final Map<String, String> fields;
  final bool ambiguous;
  final PostalResolution postalResolution;
  final String? textLayoutName;

  static const requiredAddressFields = ['DIRECCION', 'CP', 'LOCALIDAD'];
  static const optionalReviewFields = {
    'BARRIO',
    'PROVINCIA',
    'MUNICIPIO',
    'PAIS',
    'MARCA_TEXTO',
  };

  bool get hasAddress =>
      !ambiguous &&
      requiredAddressFields.every(
        (key) => fields[key]?.trim().isNotEmpty == true,
      );

  bool shouldShowReviewField(String key) =>
      !optionalReviewFields.contains(key) ||
      fields[key]?.trim().isNotEmpty == true;

  /// Address and postal code decide the route; the recipient name is the
  /// least reliable part of a faint label, so [includeRecipient] can drop it.
  String? addressKeyFor({required bool includeRecipient}) => !hasAddress
      ? null
      : [...requiredAddressFields, if (includeRecipient) 'DESTINATARIO_CANDIDATO']
            .map(
              (key) => (fields[key] ?? '')
                  .toUpperCase()
                  .replaceAll(RegExp(r'\s+'), ' ')
                  .trim(),
            )
            .join('|');

  String? get addressKey => addressKeyFor(includeRecipient: true);
}

abstract final class RealLabelProbeParser {
  static final _street = RegExp(
    r'^(?:CALLE\b|C\s*/|AVENIDA\b|AV\.?\s|AVDA\.?\s|PASEO\b|PLAZA\b|'
    r'PZA\.?\s|CAMINO\b|CARRETERA\b|CTRA\.?\s|RONDA\b|TRAVES[IÍ]A\b)',
    caseSensitive: false,
  );
  static final _postal = RegExp(
    r'(?<![A-Z0-9])(?:0[1-9]|[1-4][0-9]|5[0-2])[0-9]{3}(?![A-Z0-9])',
    caseSensitive: false,
  );

  static RealLabelProbeDraft parse(
    String text, {
    PostalCatalog? postalCatalog,
    String? countryCode,
    Set<String> routePlaceIds = const {},
    bool recipientBlock = false,
  }) {
    if (text.length > 16000) {
      throw const FormatException('Probe text limit exceeded.');
    }
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
    if (lines.length > 160) {
      throw const FormatException('Probe line limit exceeded.');
    }
    final guardedDhlLabel =
        !recipientBlock && DhlConnectTextBlock.hasHeading(lines);
    if (guardedDhlLabel) {
      final block = DhlConnectTextBlock.extract(lines, _postal);
      if (block != null) {
        final parsed = parse(
          block,
          postalCatalog: postalCatalog,
          countryCode: countryCode,
          routePlaceIds: routePlaceIds,
          recipientBlock: true,
        );
        return RealLabelProbeDraft(
          rawText: text,
          fields: parsed.fields,
          ambiguous: parsed.ambiguous,
          postalResolution: parsed.postalResolution,
          textLayoutName: DhlConnectTextBlock.name,
        );
      }
    }
    final fields = <String, String>{};
    final streets = [
      for (var i = 0; i < lines.length; i++)
        // A failed DHL text template must not fall back to its sender street.
        if (!guardedDhlLabel && _street.hasMatch(lines[i])) i,
    ];
    final postals = [
      for (var i = 0; i < lines.length; i++)
        for (final match in _postal.allMatches(lines[i])) (i, match.group(0)!),
    ];
    // Only a positively located recipient block supplies line-order semantics.
    // A general label also contains sender/reference lines and cannot use this.
    if (recipientBlock) {
      const countries = {
        'SPAIN': 'España',
        'ESPAÑA': 'España',
        'ESPANA': 'España',
        'ES': 'España',
        'NETHERLANDS': 'Países Bajos',
        'PAISES BAJOS': 'Países Bajos',
        'PAÍSES BAJOS': 'Países Bajos',
        'FRANCE': 'Francia',
        'FRANCIA': 'Francia',
        'PORTUGAL': 'Portugal',
        'GERMANY': 'Alemania',
        'DEUTSCHLAND': 'Alemania',
        'ALEMANIA': 'Alemania',
      };
      final country = lines.isEmpty
          ? null
          : countries[lines.last.toUpperCase()];
      if (country != null) fields['PAIS'] = country;
      if (streets.isEmpty && postals.length == 1 && postals.single.$1 > 0) {
        final index = postals.single.$1 - 1,
            candidate = lines[postals.single.$1 - 1];
        if (candidate.length <= 120 &&
            RegExp(r'[A-Za-zÀ-ÿ]').hasMatch(candidate) &&
            RegExp(r'[0-9]').hasMatch(candidate) &&
            !RegExp(
              r'REFERENCE|SHIPMENT|TRACK|BILLING|WEIGHT|CREATED|REMITENTE|DESTINATARIO|HTTPS?://|@',
              caseSensitive: false,
            ).hasMatch(candidate)) {
          streets.add(index);
        }
      }
    }
    var ambiguous = streets.length > 1 || postals.length > 1;
    if (streets.length == 1) {
      fields['DIRECCION'] = lines[streets.single];
      if (streets.single > 0) {
        var previousIndex = streets.single - 1, skipped = 0;
        if (recipientBlock) {
          // A corner glyph before the street can interrupt the recipient name.
          // Do not discard a line after the street: it may be a unit/door.
          while (previousIndex > 0 &&
              skipped < 2 &&
              DhlConnectTextBlock.isCornerGlyph(lines[previousIndex])) {
            previousIndex--;
            skipped++;
          }
        }
        final previous = lines[previousIndex];
        if (RegExp(r'^[A-Za-zÀ-ÿ][A-Za-zÀ-ÿ .\-]{2,79}$').hasMatch(previous) &&
            !_street.hasMatch(previous) &&
            !RegExp(
              r'AMAZON|EXPRESS|REMITENTE|DESTINATARIO|LIQUID|CYCLE|SPAIN|ESPAÑA',
              caseSensitive: false,
            ).hasMatch(previous)) {
          fields['DESTINATARIO_CANDIDATO'] = previous;
        }
      }
    }
    if (postals.length == 1) {
      final (index, postal) = postals.single;
      fields['CP'] = postal;
      final nearStreet =
          streets.length == 1 && (index - streets.single).abs() <= 6;
      final sameLine = lines[index]
          .replaceFirst(postal, '')
          .trim()
          .replaceAll(RegExp(r'^[,;:\-\s]+|[,;:\-\s]+$'), '');
      bool locality(String s) =>
          RegExp(r'^[A-Za-zÀ-ÿ][A-Za-zÀ-ÿ .\-]{2,79}$').hasMatch(s) &&
          !_street.hasMatch(s) &&
          !RegExp(
            r'^(?:ES|ESPAÑA|SPAIN|REMITENTE|DESTINATARIO|LIQUID[OA]?|CYCLE|AMAZON|EXPRESS)\b',
            caseSensitive: false,
          ).hasMatch(s) &&
          !fields.values.contains(s);
      if (nearStreet && locality(sameLine)) {
        fields['LOCALIDAD'] = sameLine;
      } else if (nearStreet && sameLine.isEmpty) {
        final adjacent = <String>[];
        if (index > 0 && locality(lines[index - 1])) {
          adjacent.add(lines[index - 1]);
        }
        if (index + 1 < lines.length && locality(lines[index + 1])) {
          adjacent.add(lines[index + 1]);
        }
        if (adjacent.length == 1) {
          fields['LOCALIDAD'] = adjacent.single;
        }
      }
    }
    // Brand text only. A smile, arrow, barcode or layout is not classified here.
    if (RegExp(r'\bAMAZON\b', caseSensitive: false).hasMatch(text)) {
      fields['MARCA_TEXTO'] = 'Amazon';
    }
    var postalResolution = const PostalResolution();
    if (postalCatalog != null && !ambiguous) {
      // Postal context belongs to the configured route/test, not to a guessed
      // country. An explicit foreign destination must not be mapped to Spain.
      final foreignDestination = RegExp(
        r'^\s*(?:FRANCE|FRANCIA|PORTUGAL|DEUTSCHLAND|GERMANY|ALEMANIA|NETHERLANDS|PA[IÍ]SES BAJOS)\s*$',
        multiLine: true,
        caseSensitive: false,
      ).hasMatch(text);
      postalResolution = foreignDestination
          ? const PostalResolution(status: PostalResolutionStatus.conflict)
          : PostalResolver.resolve(
              catalog: postalCatalog,
              countryCode: countryCode,
              postalCode: fields['CP'],
              observedLocality: fields['LOCALIDAD'],
              observedStreet: fields['DIRECCION'],
              routePlaceIds: routePlaceIds,
            );
      if (postalResolution.inferred) {
        fields['LOCALIDAD'] = postalResolution.place!.locality;
        fields['PROVINCIA'] = postalResolution.place!.province;
        if (postalResolution.place!.municipality.isNotEmpty) {
          fields['MUNICIPIO'] = postalResolution.place!.municipality;
        }
      }
      ambiguous = ambiguous || postalResolution.blocksAddress;
    }
    return RealLabelProbeDraft(
      rawText: text,
      fields: fields,
      ambiguous: ambiguous,
      postalResolution: postalResolution,
    );
  }
}

/// Requires the same complete address from two different recognition calls.
/// It does not deduplicate or register packages and never joins partial frames.
///
/// RB-OCR-039: the recipient name is the last, optional field and never stops
/// the reading, so it is not part of the agreement: a name misread in one of
/// the two frames no longer delays a complete, identical route address.
class RealLabelProbeConsensus {
  // Recent complete reads: street (letters and digits), postcode, place.
  final _reads = <({String street, String digits, String cp, String place, int rotation, int at})>[];
  int? _lastAt;
  int? confirmationMilliseconds;
  bool get confirmed => confirmationMilliseconds != null;

  static String _plain(String v) => normalizePostalName(v).replaceAll(RegExp(r'[^A-Z0-9]'), '');

  bool observe(
    RealLabelProbeDraft draft, {
    required int nowMilliseconds,
    required int rotation,
    bool includeRecipient = true,
  }) {
    if (!draft.hasAddress || (_lastAt != null && nowMilliseconds < _lastAt!)) {
      reset();
      return false;
    }
    // Test 27/11/2026 (Correos Express, 15 s to confirm): the floor of a
    // faint label alternates between «1D» and «10», and the two reads never
    // agreed. That one doubtful pair counts as the same floor here (the rider
    // confirms it with one tap before saving); any other floor still differs.
    final pattern = addressPattern(draft.fields['DIRECCION'] ?? '');
    final floor = pattern.floor.trim().toUpperCase().replaceAll(RegExp(r'[ºª°.\s-]'), '');
    final named = _plain(pattern.name);
    final portal = _plain(pattern.portal);
    final rawStreet = named.isEmpty || portal.isEmpty ? _plain(draft.fields['DIRECCION'] ?? '')
        : '$named$portal${_plain(doubtfulFloor(floor) ?? floor)}';
    final read = (
      street: rawStreet.replaceAll(RegExp(r'[0-9]'), ''),
      digits: rawStreet.replaceAll(RegExp(r'[^0-9]'), ''),
      cp: _plain(draft.fields['CP'] ?? ''),
      // The catalogue place when resolved: «VILLAVA - NAVARRA» and
      // «VILLAVA/ATARRABIA» are the same place.
      place: draft.postalResolution.place?.id ?? _plain(draft.fields['LOCALIDAD'] ?? ''),
      rotation: rotation,
      at: nowMilliseconds,
    );
    // Faint print alternates between readings (A, B, A) and changes spacing
    // or punctuation between frames. Two reads agree when the postcode, the
    // place, every digit and every street letter are equal (a misread letter
    // is never saved); spacing and punctuation never count. Any earlier read
    // of the last two seconds counts, not only the previous one.
    _reads.removeWhere((r) => nowMilliseconds - r.at > 2000 || r.rotation != rotation);
    final match = _reads.where((r) => r.cp == read.cp && r.place == read.place && r.digits == read.digits &&
        r.street == read.street).firstOrNull;
    confirmationMilliseconds = match == null ? null : nowMilliseconds - match.at;
    _reads.add(read);
    if (_reads.length > 6) _reads.removeAt(0);
    _lastAt = nowMilliseconds;
    return confirmed;
  }

  void reset() {
    _reads.clear();
    _lastAt = null;
    confirmationMilliseconds = null;
  }
}
