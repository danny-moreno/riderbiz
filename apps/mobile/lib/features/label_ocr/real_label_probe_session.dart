import 'dart:async';
import 'dart:convert';

import 'real_label_probe.dart';
import '../operator_identification/operator_evidence.dart';
import '../operator_identification/visual_logo_detector.dart';
import '../postal/address_pattern.dart';
import '../postal/postal_resolver.dart';
import '../postal/postal_route_context.dart';

/// Only explicitly labelled physical pieces are admitted automatically.
/// DEC-2026-009 (approved by Danny, 23-24/11/2026): the package code printed
/// around the address tells apart packages for the same address. Only a
/// short fingerprint is kept (never the code itself), it is never shown or
/// logged, and it is erased when the load is closed.
String? printedPieceKey(String text) {
  final raw = _printedPieceKeyRaw(text);
  if (raw == null || raw.startsWith('A:')) return raw;
  final type = raw.substring(0, raw.indexOf(':'));
  return '$type:h${pieceFingerprint(raw)}';
}

/// FNV-1a 64-bit, as 16 hex characters.
String pieceFingerprint(String value) {
  var hash = BigInt.parse('cbf29ce484222325', radix: 16);
  final prime = BigInt.parse('100000001b3', radix: 16);
  final mask = (BigInt.one << 64) - BigInt.one;
  for (final unit in utf8.encode(value)) {
    hash = ((hash ^ BigInt.from(unit)) * prime) & mask;
  }
  return hash.toRadixString(16).padLeft(16, '0');
}

/// UPU S10 check digit (Correos and other posts): weights 8 6 4 2 3 5 9 7.
bool upuS10Valid(String serial, String check) {
  const weights = [8, 6, 4, 2, 3, 5, 9, 7];
  var sum = 0;
  for (var i = 0; i < 8; i++) {
    sum += int.parse(serial[i]) * weights[i];
  }
  var digit = 11 - sum % 11;
  if (digit == 10) digit = 0;
  if (digit == 11) digit = 5;
  return digit == int.parse(check);
}

/// Danny, 24/11/2026: when no package code is read well, another reference
/// number printed on the label is used. Phone numbers, tax ids and dates are
/// never used (personal or shared by every label of a sender).
String? _otherReference(String input) {
  final phone = RegExp(r'^(?:0034|34)?[6789]\d{8}$');
  final taxId = RegExp(r'^(?:[A-HJNP-SUVW]\d{7}[0-9A-J]|\d{8}[A-Z]|[XYZ]\d{7}[A-Z])$');
  final date = RegExp(r'^(?:19|20)\d{2}(?:0[1-9]|1[0-2])(?:0[1-9]|[12]\d|3[01])$');
  final codes = <String>{};
  for (final m in RegExp(r'[A-Z0-9]{8,30}').allMatches(input)) {
    final c = m[0]!;
    final digits = c.replaceAll(RegExp(r'[^0-9]'), '').length;
    if (digits < 6 || phone.hasMatch(c) || taxId.hasMatch(c) || date.hasMatch(c) ||
        RegExp(r'^(\d)\1+$').hasMatch(c)) {
      continue;
    }
    codes.add(c);
  }
  if (codes.isEmpty) return null;
  final best = codes.toList()
    ..sort((a, b) => b.length != a.length ? b.length - a.length : a.compareTo(b));
  return 'X:${best.first}';
}

String? _printedPieceKeyRaw(String text) {
  if (text.length > 16000) return null;
  final input = text.toUpperCase().split(RegExp(r'\r?\n')).map((line) => line.trim()).join('\n');
  const code = r'([A-Z0-9][A-Z0-9-]{4,38}[A-Z0-9])';
  Set<String> codes(String label) => {
    for (final m in RegExp('^(?:$label)[ \\t]*(?:[:#=][ \\t]*|[ \\t]+)$code[ \\t]*\$', multiLine: true)
        .allMatches(input))
      if (RegExp(r'[0-9]').hasMatch(m[1]!)) m[1]!,
  };
  // GLS prints its tracking number on the logo line of the recipient block
  // («GLS. 43001340749371»): two GLS packages for one address differ there.
  final gls = {for (final m in RegExp(r'^GLS[.\s]+(\d{11,14})$', multiLine: true).allMatches(input)) m[1]!};
  if (gls.length == 1) return 'T:GLS:${gls.single}';
  // DEC-2026-009: shipment codes with a known format come first; a code
  // with a check digit is used only when the digit is right.
  final s10 = {for (final m in RegExp(r'(?<![A-Z0-9])([A-Z]{2})[ ]?(\d{8})[ ]?(\d)[ ]?([A-Z]{2})(?![A-Z0-9])').allMatches(input))
    if (upuS10Valid(m[2]!, m[3]!)) '${m[1]}${m[2]}${m[3]}${m[4]}'};
  if (s10.length == 1) return 'T:S10:${s10.single}';
  final lp = {for (final m in RegExp(r'(?<![A-Z0-9])(LP\d{14,18})(?![0-9])').allMatches(input)) m[1]!};
  if (lp.length == 1) return 'T:LP:${lp.single}';
  final pieces = codes(r'ID (?:DE |DEL )?(?:BULTO|PAQUETE)|(?:N[º°.]?|N[ÚU]MERO) (?:DE |DEL )?(?:BULTO|PAQUETE)|(?:BULTO|PAQUETE) ID|PARCEL (?:ID|NUMBER|NO\.?)|PIECE ID|PACKAGE ID|SSCC');
  if (pieces.isNotEmpty) return pieces.length == 1 ? 'P:${pieces.single}' : null;
  final shipments = codes(r'(?:N[º°.]? (?:DE )?)?EXPEDICI[ÓO]N|SHIPMENT (?:ID|NO\.?|NUMBER)');
  if (shipments.length != 1) return _otherReference(input);
  final marks = RegExp(r'^[ \t]*(?:(?:BULTO|PAQUETE|PIECE|PARCEL)[ \t]*[:#]?[ \t]*)?(\d{1,3})[ \t]*(?:/| DE | OF )[ \t]*(\d{1,3})[ \t]*$', multiLine: true)
      .allMatches(input).map((m) => (int.parse(m[1]!), int.parse(m[2]!))).toSet();
  if (marks.length != 1) return _otherReference(input);
  final (index, total) = marks.single;
  return index >= 1 && index <= total ? 'S:${shipments.single}:$index' : _otherReference(input);
}

/// Four printed digits are meaningful only within the same load, carrier and destination.
String? amazonDestinationPiece(RealLabelProbeDraft draft, String? suffix) {
  if (suffix == null || !RegExp(r'^[0-9]{4}$').hasMatch(suffix) || !draft.hasAddress) return null;
  final fields = draft.fields;
  final street = fields['DIRECCION']?.trim() ?? '';
  if (street.isEmpty) return null;
  // Route data first: street and postal code. The four digits only tell
  // apart packages for the same destination; the recipient name is not part
  // of the identity because OCR changes letters in it between frames.
  return 'A:${jsonEncode([normalizePostalName(street),
    fields['CP'], draft.postalResolution.place?.id ?? fields['LOCALIDAD'], suffix])}';
}

/// OCR noise changes a letter or two of a printed name or street between
/// frames. Two reads describe the same destination when the postal code is
/// equal and the street is nearly equal with identical digits.
int _editDistance(String a, String b) {
  var previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final row = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      final best = previous[j - 1] + cost;
      final insert = row[j - 1] + 1;
      final remove = previous[j] + 1;
      row[j] = best < insert ? (best < remove ? best : remove) : (insert < remove ? insert : remove);
    }
    previous = row;
  }
  return previous[b.length];
}

String _streetDigits(String street) => street.replaceAll(RegExp(r'[^0-9]'), '');

bool _similarText(String a, String b) {
  if (a.isEmpty || b.isEmpty) return false;
  if (a == b) return true;
  // House number, floor and door are digits: they must never be 'fixed'.
  if (a.replaceAll(RegExp(r'[^0-9]'), '') != b.replaceAll(RegExp(r'[^0-9]'), '')) return false;
  final longest = a.length > b.length ? a.length : b.length;
  if ((a.length - b.length).abs() > longest ~/ 4) return false;
  return _editDistance(a, b) <= longest ~/ 5;
}

/// True when two stored Amazon piece keys describe the same package: same
/// digits, postal code and place, and a street that differs only by OCR noise.
bool amazonPieceKeysMatch(String a, String b) {
  if (a == b) return true;
  if (!a.startsWith('A:') || !b.startsWith('A:')) return false;
  try {
    final x = jsonDecode(a.substring(2)), y = jsonDecode(b.substring(2));
    if (x is! List || y is! List || x.length != 4 || y.length != 4) return false;
    return x[3] == y[3] && x[1] == y[1] && x[2] == y[2] &&
        _similarText('${x[0]}', '${y[0]}');
  } catch (_) {
    return false;
  }
}

/// Field-by-field consensus over reads of the same Amazon label (same
/// printed digits). Each route field needs its own majority of at least two
/// reads with a single winner; a tie keeps the field unsettled. The street may
/// also take the most central of three or more reads, but only when every
/// read has the same house number, floor and door digits: digits are never
/// chosen by similarity.
({String? street, String? postal, String? locality}) _emptyVote() =>
    (street: null, postal: null, locality: null);

extension AmazonFieldVoteSettled on ({String? street, String? postal, String? locality}) {
  bool get settled => street != null && postal != null && locality != null;
}

({String? street, String? postal, String? locality}) voteAmazonFields(
    List<({String street, String raw, String postal, String locality, int at})> reads) {
  if (reads.length < 2) return _emptyVote();
  String? majority(Iterable<(String key, String raw)> values) {
    final counts = <String, int>{};
    final latest = <String, String>{};
    for (final (key, raw) in values) {
      if (key.isEmpty) continue;
      counts[key] = (counts[key] ?? 0) + 1;
      latest[key] = raw;
    }
    if (counts.isEmpty) return null;
    final top = counts.values.reduce((a, b) => a > b ? a : b);
    final leaders = counts.keys.where((k) => counts[k] == top).toList();
    return top >= 2 && leaders.length == 1 ? latest[leaders.single] : null;
  }
  var street = majority(reads.map((r) => (r.street, r.raw)));
  if (street == null && reads.length >= 3 &&
      reads.every((r) => r.street.isNotEmpty) &&
      reads.every((r) => reads.every((o) => _similarText(r.street, o.street)))) {
    int total(String v) => reads.fold<int>(0, (sum, o) => sum + _editDistance(v, o.street));
    final ranked = [...reads]..sort((x, y) => total(x.street).compareTo(total(y.street)));
    if (ranked.length < 2 || total(ranked[0].street) < total(ranked[1].street) ||
        ranked[0].street == ranked[1].street) {
      street = ranked.first.raw;
    }
  }
  final postal = majority(reads
      .where((r) => RegExp(r'^(?:0[1-9]|[1-4][0-9]|5[0-2])[0-9]{3}$').hasMatch(r.postal))
      .map((r) => (r.postal, r.postal)));
  final locality = majority(reads.map((r) => (normalizePostalName(r.locality), r.locality)));
  return (street: street, postal: postal, locality: locality);
}

class TemplateOcrRead {
  const TemplateOcrRead(
    this.text, {
    this.modelName,
    this.brandId,
    this.recipientBlock = false,
    this.operatorText = '',
    this.parsingText,
    this.pieceKey,
    this.amazonModel01 = false,
    this.amazonSuffix,
    this.conflictingCarrier = false,
    this.conflictingPiece = false,
    this.operatorTextOnly = false,
    this.isCurrentAtUse,
  });
  final String? parsingText, pieceKey, amazonSuffix;
  final bool recipientBlock, amazonModel01, conflictingCarrier, conflictingPiece;
  final String operatorText;
  final bool operatorTextOnly;
  final bool Function()? isCurrentAtUse;
  final String text;
  final String? modelName, brandId;
}

class RealLabelProbeSnapshot {
  const RealLabelProbeSnapshot(
    this.draft,
    this.confirmed,
    this.nativeMilliseconds,
    this.confirmationMilliseconds, {
    this.operatorEvidence = const OperatorEvidence(),
    this.operatorRepeated = false,
    this.visualMilliseconds = 0,
    this.firstMatchingFrameAt,
    this.layoutModelName,
    this.pieceKey,
    this.readingPiece = false,
    this.amazonModel01Confirmed = false,
    this.amazonPieceSuffix,
    this.reviewPieceKey,
    this.reviewBlocked = false,
    this.streetNotFound = false,
  });
  final RealLabelProbeDraft draft;
  /// The map does not know this street with its portal inside the read
  /// postcode: the rider corrects it now, during the reading.
  final bool streetNotFound;

  RealLabelProbeSnapshot _copy({bool? streetNotFound, bool? confirmed, OperatorEvidence? evidence,
      RealLabelProbeDraft? draft}) =>
      RealLabelProbeSnapshot(
    draft ?? this.draft, confirmed ?? this.confirmed, nativeMilliseconds, confirmationMilliseconds,
    operatorEvidence: evidence ?? operatorEvidence, operatorRepeated: evidence != null || operatorRepeated,
    visualMilliseconds: visualMilliseconds, firstMatchingFrameAt: firstMatchingFrameAt,
    layoutModelName: layoutModelName, pieceKey: pieceKey, readingPiece: readingPiece,
    amazonModel01Confirmed: amazonModel01Confirmed, amazonPieceSuffix: amazonPieceSuffix,
    reviewPieceKey: reviewPieceKey, reviewBlocked: reviewBlocked,
    streetNotFound: streetNotFound ?? this.streetNotFound);

  RealLabelProbeSnapshot withStreetNotFound() => _copy(streetNotFound: true);

  /// One complete reading whose street and portal the map knows exactly in
  /// the read postcode: the map is the second, independent confirmation, so
  /// a second identical camera frame is not needed (RB-OCR-039, 2-4 s).
  RealLabelProbeSnapshot confirmedByMap() => _copy(confirmed: true);

  /// This reading (its current operator evidence) with the address of an
  /// earlier frame of the same label that the map verified exactly.
  RealLabelProbeSnapshot confirmedByMapWith(RealLabelProbeSnapshot verified) =>
      _copy(confirmed: true, draft: verified.draft);

  /// The rider confirmed with one tap the operator of a label that shows
  /// none (marked «· elegido»). Never applied without that confirmation.
  RealLabelProbeSnapshot withChosenOperator(OperatorEvidence chosen) => _copy(evidence: chosen);

  /// The same reading with the street line the rider confirmed (for example
  /// the floor «1D» chosen instead of a doubtful «10»).
  RealLabelProbeSnapshot withStreetText(String street) => _copy(draft: RealLabelProbeDraft(
      rawText: draft.rawText, fields: {...draft.fields, 'DIRECCION': street},
      ambiguous: draft.ambiguous, postalResolution: draft.postalResolution,
      textLayoutName: draft.textLayoutName));


  final bool confirmed;
  bool get accepted => confirmed && draft.hasAddress && !invalidStreet;
  /// The printed street has no portal number or is only the locality: it
  /// cannot be routed, so it is corrected with the rider at reading time.
  bool get invalidStreet {
    final street = draft.fields['DIRECCION']?.trim() ?? '';
    return street.isNotEmpty && streetNeedsReview(street, draft.fields['LOCALIDAD'] ?? '');
  }
  final int nativeMilliseconds;
  final int? confirmationMilliseconds;
  final OperatorEvidence operatorEvidence;
  final bool operatorRepeated;
  final int visualMilliseconds;
  final int? firstMatchingFrameAt;
  final String? layoutModelName, pieceKey, amazonPieceSuffix;
  final String? reviewPieceKey;
  final bool readingPiece, amazonModel01Confirmed, reviewBlocked;

  static const addressLabels = {
    'DIRECCION': 'Dirección',
    'CP': 'Código postal',
    'LOCALIDAD': 'Localidad',
  };
  static const amazonDigits = 'AMAZON_DIGITS';
  static const postalMismatch = 'Comprueba el código postal y la localidad de la etiqueta.';
  static const streetMessage = 'Escribe la calle y el número de portal.';

  List<String> get completionFields {
    if (reviewBlocked || !operatorRepeated || !operatorEvidence.isKnown || operatorEvidence.conflict) {
      return const [];
    }
    // RB-OCR-039: the recipient name is optional and never asked for, so a
    // label with only a wrong street opens «Corrige dirección» directly.
    final missing = <String>[
      for (final key in addressLabels.keys)
        if (key != 'DESTINATARIO_CANDIDATO' && (draft.fields[key]?.trim() ?? '').isEmpty) key,
    ];
    if (!missing.contains('CP') && !missing.contains('LOCALIDAD') && draft.postalResolution.blocksAddress) {
      missing.addAll(['CP', 'LOCALIDAD']);
    }
    if (amazonModel01Confirmed && amazonPieceSuffix == null && pieceKey == null) {
      missing.add(amazonDigits);
    }
    if ((invalidStreet || streetNotFound) && !missing.contains('DIRECCION')) missing.insert(0, 'DIRECCION');
    return missing;
  }

  RealLabelProbeSnapshot complete(Map<String, String> answers, PostalCatalog catalog, PostalRouteContext route,
      {bool reviewPostalPair = false}) {
    final needed = completionFields;
    if (needed.isEmpty || needed.any((key) => (answers[key] ?? draft.fields[key] ?? '').trim().isEmpty)) {
      throw const FormatException('Completa los campos pendientes.');
    }
    final fields = Map<String, String>.of(draft.fields);
    final editable = {...needed, if (reviewPostalPair) ...['CP', 'LOCALIDAD']};
    for (final key in editable.where(addressLabels.containsKey)) {
      fields[key] = (answers[key] ?? fields[key] ?? '').trim();
    }
    if (editable.contains('DIRECCION') &&
        streetNeedsReview(fields['DIRECCION'] ?? '', fields['LOCALIDAD'] ?? '')) {
      throw const FormatException(streetMessage);
    }
    final postal = fields['CP']!;
    if (!RegExp(r'^(?:0[1-9]|[1-4][0-9]|5[0-2])[0-9]{3}$').hasMatch(postal)) {
      throw const FormatException('Introduce un código postal español de cinco cifras.');
    }
    final suffix = amazonPieceSuffix ?? answers[amazonDigits]?.trim();
    if (amazonModel01Confirmed && (suffix == null || !RegExp(r'^[0-9]{4}$').hasMatch(suffix))) {
      throw const FormatException('Introduce las cuatro cifras impresas bajo el código superior izquierdo.');
    }
    final resolution = PostalResolver.resolve(catalog: catalog, countryCode: route.countryCode,
        postalCode: postal, observedLocality: fields['LOCALIDAD'], observedStreet: fields['DIRECCION'],
        routePlaceIds: route.placeIds);
    if (resolution.blocksAddress || resolution.place == null || resolution.place!.requiresAddressReview) {
      throw const FormatException(postalMismatch);
    }
    final completed = RealLabelProbeDraft(rawText: draft.rawText, fields: fields,
        ambiguous: false, postalResolution: resolution, textLayoutName: draft.textLayoutName);
    return RealLabelProbeSnapshot(completed, true, nativeMilliseconds, confirmationMilliseconds,
        operatorEvidence: operatorEvidence, operatorRepeated: operatorRepeated, layoutModelName: layoutModelName,
        amazonModel01Confirmed: amazonModel01Confirmed, amazonPieceSuffix: suffix,
        pieceKey: amazonModel01Confirmed ? amazonDestinationPiece(completed, suffix) : (pieceKey ?? reviewPieceKey));
  }

}

/// A consecutive series of partial observations can offer assistance. Fields
/// always come from the current snapshot. Values are never pooled across labels.
class IncompleteCapturePrompt {
  String? _identity;
  int _first = 0, _last = 0;

  bool observe(RealLabelProbeSnapshot? capture, int now) {
    if (capture == null || capture.completionFields.isEmpty) {
      clear();
      return false;
    }
    final values = capture.draft.fields;
    final marker = capture.amazonPieceSuffix ?? capture.reviewPieceKey;
    final address = [for (final key in RealLabelProbeSnapshot.addressLabels.keys) values[key] ?? ''];
    if (marker == null && address.every((value) => value.isEmpty)) {
      clear();
      return false;
    }
    final identity = jsonEncode([capture.operatorEvidence.brand?.id, marker, if (marker == null) ...address]);
    if (identity != _identity || now < _last || now - _last > 3000) {
      _first = now;
      _identity = identity;
    }
    _last = now;
    return now - _first >= 1500;
  }

  void clear() {
    _identity = null;
  }
}

class RealLabelProbeSession<T> {
  RealLabelProbeSession({
    required this.recognizeText,
    required this.closePort,
    required this.clearFrame,
    required this.rotationOf,
    required this.onChanged,
    this.onDiagnostic,
    this.detectLogos,
    this.recognizeTemplateText,
    this.operatorDiagnostics = false,
    this.postcodeHint,
    this.zonePostcodes,
    this.selectedOperator,
    this.postalCatalog,
    // Preserve the public named argument while route state remains private.
    String? countryCode,
    Set<String> routePlaceIds = const {},
    int Function()? nowMilliseconds,
    // ignore: prefer_initializing_formals
  }) : _countryCode = countryCode,
       _routePlaceIds = Set.unmodifiable(routePlaceIds),
       _now = nowMilliseconds ?? (() => DateTime.now().millisecondsSinceEpoch);

  final Future<String> Function(T) recognizeText;
  final Future<TemplateOcrRead> Function(T)? recognizeTemplateText;
  final Future<void> Function() closePort;
  final void Function(T) clearFrame;
  final int Function(T) rotationOf;
  final void Function() onChanged;
  final void Function(String)? onDiagnostic;
  final Future<VisualLogoScan> Function(T)? detectLogos;
  final bool operatorDiagnostics;
  final PostalCatalog? postalCatalog;
  /// Cached postcode for a street printed without one; null starts a lookup.
  final ({String cp, String locality})? Function(String street, String locality, String province)? postcodeHint;
  /// Postcodes of the rider's zones where the read street has the read portal
  /// (street directory, Danny 01/12/2026).
  final List<String> Function(String street)? zonePostcodes;
  /// Name of the operator chosen for this reading (fallback when no carrier is visible).
  final String? Function()? selectedOperator;
  String? _countryCode;
  Set<String> _routePlaceIds;
  String? get countryCode => _countryCode;
  Set<String> get routePlaceIds => _routePlaceIds;
  final int Function() _now;
  (String?, String?, String?, int)? _pieceVote;
  final _consensus = RealLabelProbeConsensus();
  final _operatorConsensus = OperatorEvidenceConsensus();
  RealLabelProbeSnapshot? latest;
  ({String street, OperatorEvidence evidence, int at})? _lastCarrier;
  final Map<String, ({String via, String? piece, int at})> _labelVia = {};
  static final Set<String> _networkOrigins = {
    for (final b in visibleOperatorBrands) if (b.lastMile != null) b.name,
  };
  (String, int)? _amazonVote;
  // Faint print makes single digits flicker between frames. The four digits
  // are confirmed when the same value is read twice within a short window,
  // even if another value was read in between; a value read once never counts.
  static const _matrixWindowMilliseconds = 3500;
  final _matrixHistory = <({String value, int rotation, int at})>[];
  // Recent complete Amazon reads: the first one fixes the piece identity, so
  // later frames of the same label keep it despite OCR noise in name/street.
  final _amazonReads = <({String suffix, int rotation, String postal, String street, String raw, String locality, String piece, int at})>[];
  // One complete reading can survive an intervening blurry frame. It can
  // only confirm a second complete reading of the same matrix AND address.
  ({String piece, String suffix, String address, int rotation, int at})? _lastAmazon;
  // Test 02/12/2026: two Amazon labels for the same address. The second was
  // saved on a frame where its 2D code was not found, so it had no package
  // code and the reader asked «same package?». The code confirmed a moment
  // ago on this same label is kept for its next frames (same address and
  // orientation, within 3 s, Amazon still the operator).
  ({String piece, String suffix, String address, int rotation, int at})? _stableAmazon;
  static const _unreadableFrameMessage = 'No se pudo leer esta imagen. Mantén la etiqueta visible.';
  String? error;
  bool _busy = false;
  // Brand, address and rotation only. The printed piece is NOT part of the key:
  // it usually arrives a frame or two later and would restart the clock.
  (String?, String?, int)? _timedReading;
  int _firstFrameAt = 0, _previousFrameAt = 0;
  bool _disposed = false;
  int _generation = 0;
  int _samples = 0;
  int _attempts = 0;
  Future<void>? _inFlight;
  bool get isBusy => _busy;
  int get startedAttempts => _attempts;
  int get confirmedSnapshots => latest?.confirmed == true ? 1 : 0;

  void updatePostalRoute(PostalRouteContext context) {
    if (_disposed) {
      return;
    }
    final catalog = postalCatalog;
    if (catalog == null) {
      throw StateError('Postal catalogue unavailable.');
    }
    context.validate(catalog);
    clear(); // Invalidate pending frames and votes from a previous route.
    _countryCode = context.countryCode;
    _routePlaceIds = context.placeIds;
    onChanged();
  }

  Future<void> recognize(T frame) {
    if (_busy || _disposed) {
      clearFrame(frame);
      return Future<void>.value();
    }
    _busy = true;
    final work = _recognize(frame, _generation, ++_attempts);
    _inFlight = work;
    return work;
  }

  Future<(TemplateOcrRead?, int)> _readText(T frame) async {
    final clock = Stopwatch()..start();
    try {
      return (
        await recognizeTemplateText?.call(frame) ??
            TemplateOcrRead(await recognizeText(frame)),
        clock.elapsedMilliseconds,
      );
    } catch (_) {
      return (null, clock.elapsedMilliseconds);
    }
  }

  Future<VisualLogoScan> _readLogos(T frame) async {
    try {
      return await detectLogos?.call(frame) ??
          const VisualLogoScan(performed: false);
    } catch (_) {
      return const VisualLogoScan(performed: false);
    }
  }

  Future<void> _recognize(T frame, int generation, int attempt) async {
    final frameStarted = _now();
    final clock = Stopwatch()..start();
    try {
      final results = await Future.wait<Object>([
        _readText(frame),
        _readLogos(frame),
      ]);
      final (read, nativeMs) = results[0] as (TemplateOcrRead?, int);
      final recognizedText = read?.text;
      final visual = results[1] as VisualLogoScan;
      if (_disposed || generation != _generation) {
        return;
      }
      if (read?.isCurrentAtUse?.call() == false) {
        onDiagnostic?.call('REAL_READING_RESET reason=guide_changed');
        latest = null;
        _timedReading = null;
        _matrixHistory.clear();
        _amazonReads.clear();
        _lastAmazon = null;
        _amazonVote = null;
        _pieceVote = null;
        _consensus.reset();
        _operatorConsensus.reset();
        error = null;
        return;
      }
      if (recognizedText == null && visual.hits.isEmpty) {
        // One unreadable frame says nothing about the label. Keep the votes:
        // both consensus windows expire by time (2-3 s), so a stale vote can
        // never confirm a different reading. Only the visible snapshot is dropped.
        latest = null;
        error = _unreadableFrameMessage;
        onDiagnostic?.call('REAL_OCR_PROBE status=read_error');
        return;
      }
      var text = recognizedText ?? '';
      RealLabelProbeDraft draft;
      try {
        draft = RealLabelProbeParser.parse(
          read?.parsingText ?? text,
          recipientBlock: read?.recipientBlock ?? false,
          postalCatalog: postalCatalog,
          countryCode: countryCode,
          routePlaceIds: routePlaceIds,
        );
      } on FormatException {
        // Invalid/oversized OCR must not suppress an independent logo result.
        text = '';
        draft = RealLabelProbeParser.parse('');
      }
      // Spatial filtering affects extraction only. Keep the complete native
      // transcript for evidence, operator checks and the review screen.
      if (read?.parsingText != null) {
        draft = RealLabelProbeDraft(
          rawText: text,
          fields: draft.fields,
          ambiguous: draft.ambiguous,
          postalResolution: draft.postalResolution,
          textLayoutName: draft.textLayoutName,
        );
      }
      // Labels printed without a postcode (GLS recipient block, warehouse
      // labels): a postcode deduced from street, portal and the printed
      // locality or province completes the route data, marked as deduced.
      final hint = postcodeHint;
      if (hint != null && (draft.fields['CP'] ?? '').trim().isEmpty) {
        final street = draft.fields['DIRECCION']?.trim() ?? '';
        if (street.isNotEmpty && addressPattern(street).portal.isNotEmpty) {
          final source = read?.parsingText ?? text;
          final place = placeAfterStreet(source, street);
          final deduced = place.locality.isEmpty && place.province.isEmpty
              ? null : hint(street, place.locality, place.province);
          onDiagnostic?.call('REAL_POSTCODE_HINT place=${place.locality.isNotEmpty} '
              'province=${place.province.isNotEmpty} deduced=${deduced != null}');
          if (deduced != null) {
            final lines = source.split(RegExp(r'\r?\n')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
            final at = lines.indexWhere((l) => normalizePostalName(l).contains(normalizePostalName(street)));
            if (at >= 0) {
              final reparsed = RealLabelProbeParser.parse(
                  [...lines.take(at + 1), '${deduced.cp} ${deduced.locality}'].join('\n'),
                  recipientBlock: read?.recipientBlock ?? false, postalCatalog: postalCatalog,
                  countryCode: countryCode, routePlaceIds: routePlaceIds);
              if (reparsed.hasAddress) {
                draft = RealLabelProbeDraft(rawText: draft.rawText,
                    fields: {...reparsed.fields, 'CP_DEDUCIDO': '1'}, ambiguous: reparsed.ambiguous,
                    postalResolution: reparsed.postalResolution, textLayoutName: draft.textLayoutName);
              }
            }
          }
        }
      }
      // Danny, 01/12/2026: street and portal confirm the address against the
      // streets of the rider's zones; when they exist in a single zone, its
      // postcode completes the reading without waiting for the printed one,
      // marked as taken from the zone. Several zones: nothing is taken (the
      // printed postcode decides). The portal is always the one read.
      final zones = zonePostcodes;
      if (zones != null && !draft.hasAddress) {
        final street = draft.fields['DIRECCION']?.trim() ?? '';
        if (street.isNotEmpty && addressPattern(street).portal.isNotEmpty) {
          final cps = zones(street);
          onDiagnostic?.call('REAL_ZONE_CP matches=${cps.length}');
          if (cps.length == 1) {
            final place = postalCatalog?.lookup(countryCode ?? 'ES', cps.single)
                .where((p) => routePlaceIds.isEmpty || routePlaceIds.contains(p.id)).firstOrNull;
            if (place != null) {
              final reparsed = RealLabelProbeParser.parse('$street\n${place.postalCode} ${place.locality}',
                  recipientBlock: true, postalCatalog: postalCatalog, countryCode: countryCode,
                  routePlaceIds: routePlaceIds);
              if (reparsed.hasAddress) {
                draft = RealLabelProbeDraft(rawText: draft.rawText,
                    fields: {...draft.fields, ...reparsed.fields, 'DIRECCION': street, 'CP_DEDUCIDO': '1', 'CP_ZONA': '1'},
                    ambiguous: reparsed.ambiguous, postalResolution: reparsed.postalResolution,
                    textLayoutName: draft.textLayoutName);
              }
            }
          }
        }
      }
      final resolvedEvidence = OperatorEvidenceResolver.resolve(
        text: read?.operatorTextOnly == true
            ? read!.operatorText
            : read?.operatorText.isNotEmpty == true
            ? '$text\n${read!.operatorText}'
            : text,
        visualBrands: visual.hits.map((hit) => hit.brandId),
        templateBrands: read?.brandId == null ? const [] : [read!.brandId!],
      );
      final conflictingCarrier = read?.conflictingCarrier == true ||
          (read?.amazonSuffix != null && visual.hits.any((hit) => hit.brandId != 'amazon'));
      var evidence = conflictingCarrier ? const OperatorEvidence(conflict: true) : resolvedEvidence;
      // Danny, 24/11/2026: the origin (Cainiao) printed small on this label is
      // seen only in some frames; once seen, the relation stays for the label
      // («Ecoscooting (Cainiao)»). Forgotten when the label leaves.
      // The carrier mark is small and often missed in some frames of the same
      // label. A carrier seen on this same street in the last 3 s carries over
      // to frames that see no carrier at all; a different carrier never does.
      final streetSeen = normalizePostalName(draft.fields['DIRECCION'] ?? '');
      final seenAt = _now();
      final carried = _lastCarrier;
      if (!evidence.isKnown && !evidence.conflict && streetSeen.isNotEmpty && carried != null &&
          seenAt >= carried.at && seenAt - carried.at <= 3000 && _similarText(carried.street, streetSeen)) {
        evidence = carried.evidence.withoutVia();
        onDiagnostic?.call('REAL_OPERATOR_CARRIED brand=${carried.evidence.brand?.id}');
      } else if (evidence.isKnown && !evidence.conflict && streetSeen.isNotEmpty && draft.hasAddress) {
        // Test 24/11/2026: with every label for the same address, the GLS
        // seen on the label being taken away was carried onto the next
        // (Ecoscooting) label. Only a full reading of this label sets the
        // carrier, it lasts 3 s and it is forgotten when the label leaves.
        _lastCarrier = (street: streetSeen, evidence: evidence, at: seenAt);
      } else if (evidence.conflict) {
        _lastCarrier = null;
      }
      // Test 24/11/2026: a plain GLS after a GLS (Logisfashion) of the same
      // address took «Logisfashion». The origin is kept with the package code
      // of the frame where it was read, and never applied to a frame whose
      // package code is different.
      final framePiece = read?.pieceKey;
      // Only a full reading of the label keeps it, and only for 3 s.
      final viaNow = _now();
      final kept = evidence.isKnown ? _labelVia[evidence.brand!.id] : null;
      if (evidence.isKnown && evidence.via != null &&
          (draft.hasAddress || _networkOrigins.contains(evidence.via))) {
        _labelVia[evidence.brand!.id] = (via: evidence.via!, piece: framePiece ?? kept?.piece, at: viaNow);
      } else if (evidence.isKnown && evidence.via == null && kept != null &&
          // A network that always delivers through this operator (Cainiao →
          // Ecoscooting) stays for the whole label; a sender or warehouse
          // (Logisfashion) only with the same code and within 3 s.
          (_networkOrigins.contains(kept.via) ||
              (viaNow >= kept.at && viaNow - kept.at <= 3000 &&
                  (framePiece == null || kept.piece == null || framePiece == kept.piece)))) {
        evidence = evidence.withVia(kept.via);
      }

      if (read?.conflictingPiece == true || conflictingCarrier || (evidence.conflict && read?.brandId != null)) {
        draft = RealLabelProbeDraft(
          rawText: draft.rawText,
          fields: draft.fields,
          ambiguous: true,
          postalResolution: draft.postalResolution,
          textLayoutName: draft.textLayoutName,
        );
      }
      final repeated = _operatorConsensus.observe(
        evidence,
        frameId: attempt,
        nowMilliseconds: _now(),
      );
      final confirmed = _consensus.observe(
        draft,
        nowMilliseconds: _now(),
        rotation: rotationOf(frame),
        includeRecipient: read?.amazonModel01 != true,
      );
      var amazonPiece = read?.amazonModel01 == true && evidence.brand?.id == 'amazon' && !evidence.conflict
          ? amazonDestinationPiece(draft, read?.amazonSuffix) : null;
      var sameDestination = false;
      // Faint print changes a different field in almost every frame: a letter
      // of the street, one postcode digit or the locality. Requiring one frame
      // to repeat the whole address therefore delayed confirmation for many
      // seconds. Each route field is voted on its own across the recent reads
      // of the same printed digits, so a misread field is outvoted by the
      // other frames instead of restarting the count. A field is only trusted
      // once two reads agree on it (the street may also use the most central
      // of three reads); nothing is saved while any field is still split.
      var fieldsSettled = false;
      final readAt = _now();
      _amazonReads.removeWhere((r) => readAt < r.at || readAt - r.at > _matrixWindowMilliseconds);
      if (evidence.conflict) _amazonReads.clear();
      if (amazonPiece != null) {
        final suffix = read!.amazonSuffix!;
        final postal = draft.fields['CP']?.trim() ?? '';
        final rawStreet = draft.fields['DIRECCION']?.trim() ?? '';
        final rawLocality = draft.fields['LOCALIDAD']?.trim() ?? '';
        final street = normalizePostalName(rawStreet);
        final rotationNow = rotationOf(frame);
        final cluster = <({String street, String raw, String postal, String locality, int at})>[];
        for (final r in _amazonReads) {
          // Same printed digits and orientation, the same house number,
          // floor and door, plus one route anchor: the postcode or a nearly
          // equal street. Different digits are always another package or
          // another address, even for the same destination; they never vote.
          if (r.suffix == suffix && r.rotation == rotationNow &&
              _streetDigits(r.street) == _streetDigits(street) &&
              (r.postal == postal || _similarText(r.street, street))) {
            if (!sameDestination) {
              amazonPiece = r.piece;
              sameDestination = true;
            }
            cluster.add((street: r.street, raw: r.raw, postal: r.postal, locality: r.locality, at: r.at));
          }
        }
        cluster.add((street: street, raw: rawStreet, postal: postal, locality: rawLocality, at: readAt));
        final vote = voteAmazonFields(cluster);
        _amazonReads.add((suffix: suffix, rotation: rotationNow, postal: postal, street: street,
            raw: rawStreet, locality: rawLocality, piece: amazonPiece!, at: readAt));
        if (_amazonReads.length > 8) _amazonReads.removeAt(0);
        onDiagnostic?.call('REAL_FIELD_VOTE reads=${cluster.length} '
            'street_settled=${vote.street != null} postal_settled=${vote.postal != null} '
            'locality_settled=${vote.locality != null}');
        if (vote.settled) {
          fieldsSettled = true;
          draft = _withVotedFields(draft, vote.street!, vote.postal!, vote.locality!,
              otherAmbiguity: read.conflictingPiece || conflictingCarrier ||
                  (draft.ambiguous && (!draft.postalResolution.blocksAddress ||
                      RealLabelProbeParser.parse(read.parsingText ?? text,
                          recipientBlock: read.recipientBlock).ambiguous)));
          final voted = amazonDestinationPiece(draft, suffix);
          if (voted != null) amazonPiece = voted;
        }
      }
      final piece = amazonPiece ?? read?.pieceKey ?? (read?.recipientBlock == true ? null : printedPieceKey(text));
      final previous = _pieceVote;
      final vote = (piece, evidence.brand?.id,
          draft.addressKeyFor(includeRecipient: read?.amazonModel01 != true), rotationOf(frame));
      final stable = piece != null && draft.hasAddress && previous == vote;
      _pieceVote = draft.hasAddress ? vote : null;
      final addressKey = draft.addressKeyFor(includeRecipient: read?.amazonModel01 != true);
      final amazonVote = read?.amazonModel01 == true && addressKey != null &&
              evidence.brand?.id == 'amazon' && !evidence.conflict
          ? (addressKey, rotationOf(frame)) : null;
      final suffix = read?.amazonSuffix;
      final matrixVote = read?.amazonModel01 == true && suffix != null && !evidence.conflict &&
              evidence.brand?.id == 'amazon' ? (suffix, rotationOf(frame)) : null;
      final now = _now();
      final rotation = rotationOf(frame);
      final last = _lastAmazon;
      final previousTime = last?.at ?? now;
      final previousPiece = last?.piece;
      final sameWindow = last != null && !evidence.conflict && !draft.ambiguous &&
          now >= last.at && now - last.at <= 3000 && rotation == last.rotation &&
          (evidence.brand == null || evidence.brand!.id == 'amazon') &&
          (suffix == null || last.suffix == suffix) &&
          (addressKey == null || last.address == addressKey);
      final repeatedParcel = sameWindow && amazonPiece != null && previousPiece == amazonPiece;
      if (!sameWindow) {
        _lastAmazon = null;
      }
      if (amazonPiece != null && addressKey != null && suffix != null) {
        _lastAmazon = (piece: amazonPiece, suffix: suffix, address: addressKey, rotation: rotation, at: now);
      }
      final matrixRepeated = matrixVote != null && repeated &&
          _matrixHistory.any((h) => h.value == matrixVote.$1 && h.rotation == matrixVote.$2 &&
              now >= h.at && now - h.at <= _matrixWindowMilliseconds);
      if (evidence.conflict) {
        _matrixHistory.clear();
      } else if (matrixVote != null) {
        // A clearly different matrix (more than one digit) is another
        // package: its earlier reads never vote for this one. A single
        // misread digit between two equal reads is still tolerated.
        bool otherPackage(String a, String b) => a.length != b.length ||
            [for (var i = 0; i < a.length; i++) if (a[i] != b[i]) i].length > 1;
        if (_matrixHistory.any((h) => otherPackage(h.value, matrixVote.$1))) _matrixHistory.clear();
        _matrixHistory.removeWhere((h) => now < h.at || now - h.at > _matrixWindowMilliseconds);
        _matrixHistory.add((value: matrixVote.$1, rotation: matrixVote.$2, at: now));
        if (_matrixHistory.length > 8) _matrixHistory.removeAt(0);
      } else {
        _matrixHistory.removeWhere((h) => now < h.at || now - h.at > _matrixWindowMilliseconds);
      }
      final amazonConfirmed = repeatedParcel || matrixRepeated ||
          (amazonVote != null && _amazonVote == amazonVote && repeated && confirmed);
      _amazonVote = amazonVote;
      final stablePiece = stable || repeatedParcel ||
          (amazonPiece != null && (confirmed || (sameDestination && fieldsSettled)) && matrixRepeated);
      if (stablePiece && amazonPiece != null && suffix != null && addressKey != null) {
        _stableAmazon = (piece: amazonPiece, suffix: suffix, address: addressKey, rotation: rotation, at: now);
      }
      final keptAmazon = _stableAmazon;
      final carriedAmazon = !stablePiece && suffix == null && piece == null && keptAmazon != null &&
              !evidence.conflict && evidence.brand?.id == 'amazon' &&
              draft.addressKeyFor(includeRecipient: false) == keptAmazon.address &&
              rotation == keptAmazon.rotation && now >= keptAmazon.at && now - keptAmazon.at <= 3000
          ? keptAmazon : null;
      if (carriedAmazon != null) onDiagnostic?.call('REAL_AMAZON_PIECE_KEPT');
      final timingKey = draft.hasAddress && !draft.ambiguous && evidence.isKnown && !evidence.conflict
          ? (evidence.brand?.id, addressKey, rotation) : null;
      if (_timedReading != timingKey || frameStarted < _previousFrameAt || frameStarted - _previousFrameAt > 3000) {
        _firstFrameAt = frameStarted;
      }
      _timedReading = timingKey;
      _previousFrameAt = frameStarted;
      latest = RealLabelProbeSnapshot(
        draft,
        confirmed || repeatedParcel || (sameDestination && fieldsSettled && matrixRepeated),
        nativeMs,
        _consensus.confirmationMilliseconds ?? (repeatedParcel ? now - previousTime : null),
        firstMatchingFrameAt: timingKey == null ? null : _firstFrameAt,
        operatorEvidence: evidence,
        operatorRepeated: repeated || repeatedParcel,
        pieceKey: stablePiece ? piece : carriedAmazon?.piece,
        // Only codes with a known format are waited for; another reference
        // number is used when it is stable but never holds the save (test
        // 24/11/2026: waiting for it stopped Correos Express from saving).
        readingPiece: piece != null && !stablePiece && !piece.startsWith('X:'),
        amazonModel01Confirmed: amazonConfirmed,
        amazonPieceSuffix: matrixRepeated || (stablePiece && amazonPiece != null) ? suffix : carriedAmazon?.suffix,
        reviewPieceKey: read?.pieceKey,
        reviewBlocked: read?.conflictingPiece == true || conflictingCarrier || evidence.conflict ||
            (draft.ambiguous && (!draft.postalResolution.blocksAddress ||
                RealLabelProbeParser.parse(read?.parsingText ?? text,
                    recipientBlock: read?.recipientBlock ?? false).ambiguous)) ||
            RegExp(r'^\s*(?:FRANCE|FRANCIA|PORTUGAL|DEUTSCHLAND|GERMANY|NETHERLANDS|PA[IÍ]SES BAJOS)\s*$',
                multiLine: true, caseSensitive: false).hasMatch(text),
        visualMilliseconds: visual.elapsedMilliseconds,
        layoutModelName: read?.modelName ?? draft.textLayoutName,
      );
      error = null;
      _samples++;
      if (postalCatalog != null) {
        onDiagnostic?.call(
          'REAL_POSTAL sample=$_samples '
          'status=${draft.postalResolution.status.name} '
          'candidates=${draft.postalResolution.candidates.length} '
          'catalog_complete=${draft.postalResolution.completeForCode}',
        );
      }
      // Deliberate allowlist: no text, field values, hashes or native errors.
      onDiagnostic?.call(
        'REAL_OCR_PROBE sample=$_samples '
        'elapsed_ms=${clock.elapsedMilliseconds} chars=${text.length} '
        'address_fields=${['DIRECCION', 'CP', 'LOCALIDAD'].where(draft.fields.containsKey).length} '
        'missing=${[for (final f in const ['DIRECCION', 'CP', 'LOCALIDAD']) if (!draft.fields.containsKey(f)) f.toLowerCase()].join('+')} '
        'spatial_filtered=${read?.parsingText != null && read!.parsingText != text} '
        'ambiguous=${draft.ambiguous} confirmed=$confirmed accepted=${latest!.accepted} model_used=${read?.brandId != null || draft.textLayoutName != null} text_layout=${draft.textLayoutName != null} '
        'confirmation_ms=${_consensus.confirmationMilliseconds ?? -1} '
        'amazon_model=${read?.amazonModel01 == true} digits_read=${read?.amazonSuffix != null} piece_stable=${stablePiece && piece != null} '
        'prev_piece_same=${last != null && amazonPiece != null && last.piece == amazonPiece} '
        'prev_digits_same=${last != null && suffix != null && last.suffix == suffix} '
        'prev_address_same=${last != null && addressKey != null && last.address == addressKey}',
      );
      if (detectLogos != null || operatorDiagnostics) {
        onDiagnostic?.call(
          'REAL_OPERATOR sample=$_samples '
          'brand=${evidence.brand?.id ?? 'unknown'} '
          'source=${evidence.source?.name ?? 'none'} repeated=$repeated '
          'conflict=${evidence.conflict} logo_hits=${visual.hits.length} '
          'visual_ms=${visual.elapsedMilliseconds} native_ms=$nativeMs',
        );
      }
    } catch (_) {
      if (!_disposed && generation == _generation) {
        latest = null;
        _timedReading = null;
        _matrixHistory.clear();
        _amazonReads.clear();
        _lastAmazon = null;
        _amazonVote = null;
        _pieceVote = null;
        _consensus.reset();
        _operatorConsensus.reset();
        error = _unreadableFrameMessage;
        onDiagnostic?.call('REAL_OCR_PROBE status=read_error');
      }
    } finally {
      clearFrame(frame);
      _busy = false;
      if (!_disposed) {
        onChanged();
      }
    }
  }

  /// Rebuilds the draft with the voted route fields and resolves the postal
  /// pair again, so a postcode misread in this frame cannot keep a conflict
  /// that the other frames of the same label have already outvoted.
  RealLabelProbeDraft _withVotedFields(RealLabelProbeDraft draft, String street, String postal,
      String locality, {required bool otherAmbiguity}) {
    final fields = {...draft.fields, 'DIRECCION': street, 'CP': postal, 'LOCALIDAD': locality};
    var resolution = draft.postalResolution;
    final catalog = postalCatalog;
    if (catalog != null) {
      resolution = PostalResolver.resolve(catalog: catalog, countryCode: countryCode,
          postalCode: postal, observedLocality: locality, observedStreet: street,
          routePlaceIds: routePlaceIds);
      if (resolution.inferred) {
        fields['LOCALIDAD'] = resolution.place!.locality;
        fields['PROVINCIA'] = resolution.place!.province;
        if (resolution.place!.municipality.isNotEmpty) {
          fields['MUNICIPIO'] = resolution.place!.municipality;
        }
      }
    }
    return RealLabelProbeDraft(
      rawText: draft.rawText,
      fields: fields,
      ambiguous: otherAmbiguity || resolution.blocksAddress,
      postalResolution: resolution,
      textLayoutName: draft.textLayoutName,
    );
  }

  /// The label in front changed: nothing seen on the previous one carries over.
  void forgetCarrier() {
    _lastCarrier = null;
    _stableAmazon = null;
    _labelVia.clear();
    _operatorConsensus.reset();
  }

  void clear() {
    _labelVia.clear();
    _generation++;
    _lastCarrier = null;
    latest = null;
        _timedReading = null;
    error = null;
    _matrixHistory.clear();
    _amazonReads.clear();
    _stableAmazon = null;
    _lastAmazon = null;
    _amazonVote = null;
    _pieceVote = null;
    _consensus.reset();
    _operatorConsensus.reset();
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    clear();
    unawaited(_close());
  }

  Future<void> _close() async {
    try {
      await _inFlight;
      await closePort();
    } catch (_) {
      // Native errors may contain text. Never print them.
    }
  }
}
