/// Visible brand/network identity; never a legal entity, service or last mile.
class VisibleOperatorBrand {
  const VisibleOperatorBrand(this.id, this.name, this.textPattern, {this.commerce = false, this.lastMile});
  final String id;
  /// RiderBiz works only with last-mile operators: a network that delivers in
  /// Spain through another operator is read as that operator.
  final String? lastMile;
  final String name;
  /// Exact printed name only; never a similarity match.
  final String textPattern;
  final bool commerce;
}

/// Generated from tool/operators/operadoras_espana.json, the single list of
/// Spanish operators (also published to Drive). A test keeps both in sync.
/// Shippers and shipping platforms in that list are never operators.
const visibleOperatorBrands = [
  VisibleOperatorBrand('amazon', 'Amazon', r'\bAMAZON\b', commerce: true),
  VisibleOperatorBrand('dhl', 'DHL', r'\bDHL\b'),
  VisibleOperatorBrand('ctt_express', 'CTT Express', r'\bCTT\s+EXPRESS\b'),
  VisibleOperatorBrand('gls', 'GLS', r'\bGLS\b|\bBUSINESS\s?PARCEL\b|\bGLS-GROUP\b'),
  VisibleOperatorBrand('correos_express', 'Correos Express', r'\bCORREOS\s+EXPRESS\b|\bE-?PA[QO0]\s?24\b'),
  VisibleOperatorBrand('correos', 'Correos', r'\bCORREOS\b'),
  VisibleOperatorBrand('seur', 'SEUR', r'\bSEUR\b'),
  VisibleOperatorBrand('mrw', 'MRW', r'\bMRW\b'),
  VisibleOperatorBrand('ups', 'UPS', r'\bUPS\b'),
  VisibleOperatorBrand('dpd', 'DPD', r'\bDPD\b', lastMile: 'seur'),
  VisibleOperatorBrand('fedex', 'FedEx', r'\bFEDEX\b'),
  VisibleOperatorBrand('tnt', 'TNT', r'\bTNT\b', lastMile: 'fedex'),
  VisibleOperatorBrand('inpost', 'InPost', r'\bINPOST\b'),
  VisibleOperatorBrand('nacex', 'NACEX', r'\bNACEX\b'),
  VisibleOperatorBrand('tipsa', 'TIPSA', r'\bTIPSA\b'),
  VisibleOperatorBrand('ontime', 'Ontime', r'\bONTIME\b'),
  VisibleOperatorBrand('paack', 'Paack', r'\bPAACK\b'),
  VisibleOperatorBrand('envialia', 'Envialia', r'\bENVIALIA\b'),
  VisibleOperatorBrand('zeleris', 'Zeleris', r'\bZELERIS\b'),
  VisibleOperatorBrand('cainiao', 'Cainiao', r'\bCAI\s?NI(?:A|Λ|/\\)O\b|\bLP\d{14,18}\b|\bCLAIM\s+WEIGHT\b', lastMile: 'ecoscooting'),
  VisibleOperatorBrand('citibox', 'Citibox', r'\bCITIBOX\b'),
  VisibleOperatorBrand('mondial_relay', 'Mondial Relay', r'\bMONDIAL\s+RELAY\b', lastMile: 'inpost'),
  VisibleOperatorBrand('asendia', 'Asendia', r'\bASENDIA\b'),
  VisibleOperatorBrand('redur', 'Redur', r'\bREDUR\b'),
  VisibleOperatorBrand('ecoscooting', 'Ecoscooting', r'\bECO\s?SC[O0]{1,2}T[I1L]NG\b|\bSC[O0]{2}T[I1L]NG\b|\bURBAN\s+DELIVERY\s+HEROES\b'),
];

/// The one format shown on every screen, report and CSV: «Ecoscooting
/// (Cainiao)». Labels saved earlier as «Ecoscooting · vía Cainiao» are shown
/// the same way.
String shownOperator(String label) {
  final m = RegExp(r'^(.+?) · vía (.+)$').firstMatch(label.trim());
  return m == null ? label.trim() : '${m[1]} (${m[2]})';
}

/// Brands printed on labels that never deliver: warehouses, senders and
/// shipping platforms (shippers of the single list). They are only reported
/// beside the last-mile operator («GLS (Logisfashion)»), never counted.
class VisibleOriginBrand {
  const VisibleOriginBrand(this.id, this.name, this.textPattern);
  final String id;
  final String name;
  final String textPattern;
}

const visibleOriginBrands = [
  VisibleOriginBrand('logisfashion', 'Logisfashion', r'\bLOGISFASHION\b'),
  VisibleOriginBrand('sendcloud', 'Sendcloud', r'\bSENDCLOUD\b'),
  VisibleOriginBrand('packlink', 'Packlink', r'\bPACKLINK\b'),
];

enum OperatorEvidenceSource { text, logo, both, template, combined, selected }

class OperatorEvidence {
  const OperatorEvidence({
    this.brand,
    this.source,
    this.conflict = false,
    this.commerceBrand,
    this.candidates = const [],
    this.via,
  });
  final VisibleOperatorBrand? brand;
  /// Origin network, warehouse or platform printed with the last-mile
  /// operator. Shown only; the operator alone is used for accounting.
  final String? via;
  /// One compact line for the reader, the summary and the reports.
  String? get label => brand == null ? null
      : source == OperatorEvidenceSource.selected ? '${brand!.name} · elegido'
      : via == null ? brand!.name : '${brand!.name} ($via)';

  /// The operator the rider chose for this reading, used only when the label
  /// shows no carrier at all (a small logo or product code out of focus).
  /// Never over another carrier. For Amazon the four digits, when read,
  /// still tell apart packages for the same destination.
  static OperatorEvidence? fromSelected(String? selectedName) {
    final name = (selectedName ?? '').toLowerCase().replaceAll(RegExp(r'[\s._-]+'), '');
    if (name.isEmpty) return null;
    for (final b in visibleOperatorBrands) {
      if (b.lastMile != null) continue;
      final id = b.id.replaceAll('_', ''), brand = b.name.toLowerCase().replaceAll(RegExp(r'[\s._-]+'), '');
      if (name == id || name == brand || (b.id == 'dhl' && name.startsWith('dhl'))) {
        return OperatorEvidence(brand: b, source: OperatorEvidenceSource.selected, candidates: [b.id]);
      }
    }
    return null;
  }
  final OperatorEvidenceSource? source;
  final bool conflict;
  final VisibleOperatorBrand? commerceBrand;
  final List<String> candidates;
  bool get isKnown => brand != null && !conflict;

  OperatorEvidence withoutVia() => via == null ? this : OperatorEvidence(brand: brand, source: source,
      conflict: conflict, commerceBrand: commerceBrand, candidates: candidates);

  OperatorEvidence withVia(String origin) => OperatorEvidence(brand: brand, source: source,
      conflict: conflict, commerceBrand: commerceBrand, candidates: candidates, via: origin);
}

abstract final class OperatorEvidenceResolver {
  static Set<String> textBrands(String text) {
    if (text.length > 16000) {
      return {};
    }
    final lines = text.toUpperCase().split(RegExp(r'\r?\n'));
    // Do not infer a carrier from a recipient's street or an email/URL.
    final eligible = lines
        .where(
          (s) =>
              s.length <= 100 &&
              !RegExp(
                r'^\s*(?:C\s*/|AV(?:DA)?\.?\s|PASEO\b|PLAZA\b|PZA\.?\s|CAMINO\b|CTRA\.?\s|CARRETERA\b|RONDA\b|TRAVES[IÍ]A\b)',
              ).hasMatch(s) &&
              !RegExp(
                // «PILOT - CORREOS STD»: the sender's shipping-software
                // sticker names a service, never the delivering operator.
                r'CALLE|AVENIDA|DIRECCI[OÓ]N|DESTINATARIO|REMITENTE|@|HTTPS?://|WWW\.(?!GLS-GROUP)|\bPILOT\b',
                caseSensitive: false,
              ).hasMatch(s),
        )
        .join(' ')
        // «OTV_GLS»: an underscore separates words on warehouse labels.
        .replaceAll('_', ' ');
    final result = <String>{};
    final patterns = {
      for (final b in visibleOperatorBrands)
        if (b.id != 'correos') b.id: b.textPattern,
    };
    for (final entry in patterns.entries) {
      if (RegExp(entry.value).hasMatch(eligible)) {
        result.add(entry.key);
      }
    }
    if (!result.contains('correos_express') &&
        RegExp(visibleOperatorBrands.firstWhere((b) => b.id == 'correos').textPattern).hasMatch(eligible)) {
      result.add('correos');
    }
    return result;
  }

  static List<String> originBrands(String text) {
    if (text.length > 16000) return const [];
    final upper = text.toUpperCase();
    return [for (final b in visibleOriginBrands) if (RegExp(b.textPattern).hasMatch(upper)) b.name];
  }

  static OperatorEvidence resolve({
    required String text,
    required Iterable<String> visualBrands,
    Iterable<String> templateBrands = const [],
  }) {
    final fromText = textBrands(text);
    final known = {for (final b in visibleOperatorBrands) b.id: b};
    final fromLogo = visualBrands.where(known.containsKey).toSet();
    final fromTemplate = templateBrands.where(known.containsKey).toSet();
    // Only last-mile operators: Cainiao becomes Ecoscooting, DPD becomes SEUR,
    // Mondial Relay becomes InPost and TNT becomes FedEx (RB-OPS-001-A).
    String last(String id) => known[id]!.lastMile ?? id;
    final printed = {...fromText, ...fromLogo, ...fromTemplate};
    // A network that delivers through another one (Cainiao, DPD…) is only
    // its origin when a last-mile operator is printed too («Correos
    // (Cainiao)»); alone, it stands for its usual last-mile operator.
    // Cainiao is a logistics platform whose parcels other last-mile operators
    // also deliver; DPD, TNT or Mondial Relay are delivering networks, so with
    // another operator printed they stay a conflict.
    const platforms = {'cainiao'};
    final mapped = printed.where((id) => known[id]!.lastMile != null).toSet();
    final direct = printed.difference(mapped);
    final hasNetwork = direct.any((id) => !known[id]!.commerce);
    final all = {...direct, for (final id in mapped) if (!hasNetwork || !platforms.contains(id)) last(id)};
    final networks = all.where((id) => !known[id]!.commerce).toList()..sort();
    final commerce = all.where((id) => known[id]!.commerce).toList()..sort();
    if (networks.length > 1 || (networks.isEmpty && commerce.length > 1)) {
      return OperatorEvidence(
        conflict: true,
        candidates: List.unmodifiable(all.toList()..sort()),
      );
    }
    final id = networks.isNotEmpty ? networks.single : commerce.firstOrNull;
    if (id == null) {
      return const OperatorEvidence();
    }
    bool seen(Set<String> ids) => ids.map(last).contains(id);
    final source = seen(fromTemplate)
        ? (seen(fromText) || seen(fromLogo)
              ? OperatorEvidenceSource.combined
              : OperatorEvidenceSource.template)
        : seen(fromText) && seen(fromLogo)
        ? OperatorEvidenceSource.both
        : seen(fromText)
        ? OperatorEvidenceSource.text
        : OperatorEvidenceSource.logo;
    final via = [
      for (final seenId in mapped) known[seenId]!.name,
      ...originBrands(text),
    ].firstOrNull;
    return OperatorEvidence(
      brand: known[id],
      via: via,
      source: source,
      commerceBrand: networks.isNotEmpty && commerce.isNotEmpty
          ? known[commerce.first]
          : null,
      candidates: List.unmodifiable(all.toList()..sort()),
    );
  }
}

/// Two separate captures, not two modalities of the same capture.
class OperatorEvidenceConsensus {
  final Map<String, int> _seen = {};
  int? _lastSeenAt;
  String? _brandId;
  int? _lastAt;
  int? _frameId;
  bool confirmed = false;

  bool observe(
    OperatorEvidence evidence, {
    required int frameId,
    required int nowMilliseconds,
  }) {
    if (evidence.conflict || (_lastAt != null && nowMilliseconds < _lastAt!)) {
      reset();
      _frameId = frameId;
      return false;
    }
    // A frame where no carrier is visible (a matrix or logo outside the
    // frame for an instant) is absence of evidence, not a different carrier:
    // it does not restart the count. Only a different carrier, a conflict or
    // the time window does.
    if (evidence.brand == null) {
      _frameId = frameId;
      return false;
    }
    if (frameId == _frameId) {
      if (_brandId != evidence.brand!.id) {
        reset();
        _frameId = frameId;
        return false;
      }
      return confirmed;
    }
    final fresh = _lastAt != null && nowMilliseconds - _lastAt! <= 3000;
    // Danny, 01/12/2026: Amazon is only recognised in the frames that read
    // its 2D code, alternating with frames without carrier. Seen twice on
    // the same label with no other carrier, it counts (the label leaving
    // resets this, as every other memory of the label).
    final id = evidence.brand!.id;
    // Only sightings of the live label count (none older than 3 s).
    if (_lastSeenAt != null && nowMilliseconds - _lastSeenAt! > 3000) _seen.clear();
    _lastSeenAt = nowMilliseconds;
    _seen[id] = (_seen[id] ?? 0) + 1;
    final onlyThis = _seen.keys.every((k) => k == id);
    confirmed = (_brandId == id && fresh) || (onlyThis && _seen[id]! >= 2);
    _brandId = evidence.brand!.id;
    _frameId = frameId;
    _lastAt = nowMilliseconds;
    return confirmed;
  }

  void reset() {
    _seen.clear();
    _lastSeenAt = null;
    _brandId = null;
    _lastAt = null;
    _frameId = null;
    confirmed = false;
  }
}
