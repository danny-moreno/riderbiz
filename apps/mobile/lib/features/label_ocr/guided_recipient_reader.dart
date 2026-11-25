import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show MethodChannel, MissingPluginException, PlatformException;

import '../label_models/label_model.dart';
import 'amazon_model_01.dart';
import '../operator_identification/operator_evidence.dart';
import 'dhl_connect_spatial_block.dart';
import 'guided_recipient_input.dart';
import 'label_ocr_session.dart';
import 'ocr_text_observation.dart';
import 'real_label_probe_session.dart';

/// Reads both regions from one camera frame. Context text is reduced to brand
/// names before it leaves this method; it never supplies address fields.
class GuidedRecipientReader {
  static const _layout = MethodChannel('riderbiz/label-layout');

  static Future<String?> _readDhlMatrix(Uint8List pixels, int width, int height) async {
    try {
      return await _layout.invokeMethod<String>('readDhlPiece', {
        'pixels': pixels, 'width': width, 'height': height,
      });
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<TemplateOcrRead> read({
    required LabelOcrFrame frame,
    required LabelRegion region,
    required bool enhance,
    required Future<OcrTextObservation> Function(LabelOcrFrame) recognize,
    required bool Function() isCurrent,
    Future<OcrTextObservation> Function(LabelOcrFrame)? recognizeContext,
    Future<AmazonLabelRead?> Function(LabelOcrFrame, OcrTextObservation, String)? matchAmazon,
    Future<String?> Function(Uint8List, int, int)? decodeDhl,
    void Function(String)? diagnostic,
  }) async {
    final clock = Stopwatch()..start();
    final input = await GuidedRecipientInput.prepareOffThread(frame.bytes,
        width: frame.width, height: frame.height, rowStride: frame.bytesPerRow,
        rotation: frame.rotation, region: region, enhance: enhance);
    try {
      if (!isCurrent()) throw StateError('Guide changed.');
      LabelOcrFrame wrap(bool recipient) {
        final part = recipient ? input.recipient : input.operatorContext;
        return LabelOcrFrame(bytes: part.bytes, width: part.width,
          height: part.height, bytesPerRow: part.width, rotation: part.rotation,
          format: LabelFrameFormat.nv21);
      }
      final crop = wrap(true);
      late OcrTextObservation address;
      late String addressText;
      late bool hasReference;
      var attemptedAmazon = false;
      AmazonLabelRead? amazonRead;
      final watch = Stopwatch()..start();
      var addressMs = -1, contextMs = -1, amazonMs = -1;
      Future<void> readAddress() async {
        address = await recognize(crop);
        addressMs = watch.elapsedMilliseconds;
        if (!isCurrent()) throw StateError('Guide changed.');
        addressText = guidedRecipientText(address);
        hasReference = address.lines.any((row) =>
            RegExp(r'^(?:ES\s*\d{6}\s*)?\d{4}$', caseSensitive: false).hasMatch(row.text.trim()));
        // With a visible reference this same check is required for every carrier.
        // Start it as soon as address OCR returns and still await current carrier evidence.
        if (hasReference && matchAmazon != null && recognizeContext != null) {
          attemptedAmazon = true;
          final from = watch.elapsedMilliseconds;
          amazonRead = await matchAmazon(crop, address, addressText);
          amazonMs = watch.elapsedMilliseconds - from;
        }
      }
      late OcrTextObservation context;
      if (recognizeContext != null) {
        await Future.wait<void>([readAddress(), recognizeContext(wrap(false)).then<void>((value) {
          context = value;
          contextMs = watch.elapsedMilliseconds;
        })]);
      } else {
        await readAddress();
        if (!isCurrent()) throw StateError('Guide changed.');
        final from = watch.elapsedMilliseconds;
        context = await recognize(wrap(false));
        contextMs = watch.elapsedMilliseconds - from;
      }
      if (!isCurrent()) throw StateError('Guide changed.');
      // A carrier logo line framed with the recipient («GLS.», or the name
      // followed only by its tracking number) also identifies the carrier.
      // A brand word inside an address or a name line never does.
      final brands = {
        ...OperatorEvidenceResolver.textBrands(context.text),
        ...carrierLogoLines(address.lines.map((l) => l.text)),
      };
      final onlyDhl = brands.length == 1 && brands.contains('dhl');
      final destination = onlyDhl ? dhlDestination(address) : null;
      final depot = spatialDepotRecipient(address);
      // Another carrier visible in the frame: the Amazon matrix search (the
      // costliest native step) is skipped, saving time on every other label.
      final clearlyOther = destination != null ||
          (depot != null && brands.length == 1 && !brands.contains('amazon')) ||
          (brands.isNotEmpty && !brands.contains('amazon'));
      if (!attemptedAmazon && matchAmazon != null && (!clearlyOther || hasReference)) {
        amazonRead = await matchAmazon(crop, address, addressText);
      }
      final operatorText = visibleOperatorBrands
          .where((brand) => brands.contains(brand.id))
          .map((brand) => brand.name)
          // A warehouse or platform printed on the label is only reported
          // beside the operator («GLS (Logisfashion)»).
          .followedBy(OperatorEvidenceResolver.originBrands(context.text)).join('\n');
      final match = brands.every((id) => id == 'amazon') ? amazonRead : null;
      // GLS prints the recipient block without a postcode: the destination
      // postcode sits beside the big routing code. Only that postcode is
      // taken from outside the frame, and only on a GLS label.
      final glsText = match == null && brands.length == 1 && brands.contains('gls')
          ? glsRecipientWithPostcode(addressText, context, diagnostic: diagnostic) : null;
      final text = match?.recipient ?? glsText ?? addressText;
      final amazon = match != null;
      final printed = printedPieceKey('${context.text}\n${address.text}');
      final dhl = destination == null ? null : await dhlMatrixPiece(
          frame, region, destination.postal, destination.pitch, decode: decodeDhl ?? _readDhlMatrix);
      if (!isCurrent()) {
        throw StateError('Guide changed.');
      }
      final matrix = dhl?.key;
      final conflictingPiece = dhl?.conflict == true || printed != null && matrix != null && printed != matrix;
      diagnostic?.call('REAL_GUIDED_RECIPIENT recipient_width=${input.recipient.width} '
          'recipient_height=${input.recipient.height} context_width=${input.operatorContext.width} '
          'context_height=${input.operatorContext.height} rotation=${frame.rotation} '
          'enhanced=$enhance elapsed_ms=${clock.elapsedMilliseconds} '
          // Why a frame is or is not read as Amazon model 01. Counts and flags only.
          'reference_row=$hasReference amazon_tried=${attemptedAmazon || (matchAmazon != null && (!clearlyOther || hasReference))} '
          'amazon_read=${amazonRead != null} amazon_digits=${amazonRead?.suffix != null} '
          'context_brands=${brands.length} context_amazon=${brands.contains('amazon')} '
          'other_layout=$clearlyOther '
          // Which carrier words the context OCR saw at all (brand words only,
          // never label data), to tell a missed logo from a missed pattern.
          'brand_tokens=${_brandTokens('${context.text}\n${address.text}')} '
          'address_ms=$addressMs context_ms=$contextMs amazon_ms=$amazonMs');
      return TemplateOcrRead(text,
        parsingText: match == null ? destination?.text ?? depot ??
            recipientAboveDepotLine(address.text) ?? glsText ?? text : text,
        recipientBlock: true,
        operatorText: operatorText, operatorTextOnly: true,
        pieceKey: conflictingPiece ? null : matrix ?? printed,
        conflictingPiece: conflictingPiece,
        conflictingCarrier: amazonRead?.suffix != null && match == null,
        amazonSuffix: match?.suffix, isCurrentAtUse: isCurrent,
        modelName: amazon ? AmazonModel01.name : 'Encuadre guiado del destinatario',
        brandId: amazon ? 'amazon' : null, amazonModel01: amazon);
    } finally {
      input.clear();
    }
  }
}

/// Brands printed as a logo line: only the brand name, optionally followed by
/// a long tracking number. Used for the framed recipient crop.
Set<String> carrierLogoLines(Iterable<String> lines) {
  final found = <String>{};
  for (final raw in lines) {
    final line = raw.trim().toUpperCase().replaceAll(RegExp(r'[.·]+'), ' ').trim();
    // Correos Express prints its product beside the recipient as a line of
    // its own, after the route code: «93 - ePAQ24».
    if (RegExp(r'^(?:\d{1,3}\s*[-–]\s*)?E-?PA[QO0]\s?24$').hasMatch(line)) {
      found.add('correos_express');
      continue;
    }
    final m = RegExp(r'^([A-Z][A-Z ]{1,24}?)(?:\s+\d{8,})?$').firstMatch(line);
    if (m == null) continue;
    final brands = OperatorEvidenceResolver.textBrands(m[1]!);
    if (brands.length == 1 && RegExp(visibleOperatorBrands.firstWhere((b) => b.id == brands.single).textPattern)
        .stringMatch(m[1]!)?.length == m[1]!.trim().length) {
      found.addAll(brands);
    }
  }
  return found;
}

/// GLS (Spain): name, street, locality and province, with no postcode in the
/// recipient block. The destination postcode is the single standalone
/// five-digit line of the label (beside the routing code, optionally with the
/// piece count «1/1»). It is joined to the recipient's own locality line; the
/// street and the name always come from the framed recipient block. Returns
/// null when the block already has a postcode or the postcode is not unique.
String? glsRecipientWithPostcode(String recipientText, OcrTextObservation context,
    {void Function(String)? diagnostic}) {
  String? fail(String reason) {
    diagnostic?.call('REAL_GLS_POSTCODE applied=false reason=$reason');
    return null;
  }
  if (recipientText.length > 16000 || context.lines.length > 400) return fail('too_large');
  final postal = RegExp(r'(?<![A-Z0-9])(?:0[1-9]|[1-4][0-9]|5[0-2])[0-9]{3}(?![A-Z0-9])', caseSensitive: false);
  final standalone = RegExp(r'^\s*((?:0[1-9]|[1-4][0-9]|5[0-2])[0-9]{3})\s*(?:\d{1,3}\s*/\s*\d{1,3})?\s*$');
  final all = recipientText.split(RegExp(r'\r?\n')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  // The routing block (depot name over the standalone postcode) can fall
  // inside the frame too: its postcode counts, its lines never join the address.
  final codes = <String>{};
  final lines = <String>[];
  for (var i = 0; i < all.length; i++) {
    final m = standalone.firstMatch(all[i]);
    if (m != null) {
      codes.add(m[1]!);
      continue;
    }
    if (carrierLogoLines([all[i]]).isEmpty) lines.add(all[i]);
  }
  if (lines.isEmpty) return fail('empty_block');
  if (lines.any(postal.hasMatch)) return fail('block_has_postcode');
  for (final row in context.lines) {
    if (standalone.firstMatch(row.text) case final m?) codes.add(m[1]!);
  }
  if (codes.length != 1) return fail('postcode_candidates_${codes.length}');
  final street = lines.indexWhere((l) => RegExp(r'\d').hasMatch(l) && RegExp(r'\p{L}{3}', unicode: true).hasMatch(l));
  if (street < 0 || street + 1 >= lines.length) return fail('no_street_or_locality');
  final locality = lines[street + 1];
  if (RegExp(r'\d').hasMatch(locality) || !RegExp("^\\p{L}[\\p{L} .'’/-]+\$", unicode: true).hasMatch(locality)) {
    return fail('locality_not_text');
  }
  diagnostic?.call('REAL_GLS_POSTCODE applied=true');
  return [...lines.take(street + 1), '${codes.single} $locality'].join('\n');
}

/// Align the three destination rows without assuming a street-type prefix or
/// depending on the order of ML Kit's text blocks. All rows are from the guide.
({String text, OcrTextLine postal, double pitch})? dhlDestination(OcrTextObservation observation) {
  final rows = observation.lines;
  if (rows.length > 160 || rows.any((row) => !row.valid)) {
    return null;
  }
  final postalPattern = RegExp(r'^(?:0[1-9]|[1-4]\d|5[0-2])\d{3}\s+\p{L}[\p{L} .’/-]*$', unicode: true);
  final postals = rows.where((row) => postalPattern.hasMatch(row.text.trim())).toList();
  if (postals.length != 1) {
    return null;
  }
  final postal = postals.single;
  List<OcrTextLine> preceding(OcrTextLine row) => rows.where((other) =>
      (other.left - row.left).abs() <= postal.height * .85 &&
      other.top >= row.top - postal.height * 2.45 &&
      other.top <= row.top - postal.height * .55).toList()
      ..sort((a, b) => b.top.compareTo(a.top));
  final abovePostal = preceding(postal);
  if (abovePostal.isEmpty) {
    return null;
  }
  final street = abovePostal.first;
  final pitch = postal.top - street.top;
  final streetText = street.text.trim();
  if (!RegExp(r'\p{L}', unicode: true).hasMatch(streetText) || !RegExp(r'\d').hasMatch(streetText)) {
    return null;
  }
  final aboveStreet = preceding(street);
  if (aboveStreet.isEmpty) {
    return null;
  }
  final name = aboveStreet.first;
  if (!RegExp(r"^\p{L}[\p{L} .’'-]{2,79}$", unicode: true).hasMatch(name.text.trim()) ||
      ((street.top - name.top) - pitch).abs() > pitch * .48) {
    return null;
  }
  final below = rows.where((row) => (row.left - postal.left).abs() <= postal.height &&
      row.top > postal.top && row.top < postal.top + pitch * 1.8);
  if (below.any((row) => RegExp(r'^(FRANCE|FRANCIA|PORTUGAL|DEUTSCHLAND|GERMANY|NETHERLANDS|PAÍSES BAJOS)$',
      caseSensitive: false).hasMatch(row.text.trim()))) {
    return null;
  }
  final country = below.where((row) => RegExp(r'^(?:ESPAÑA|ESPANA|SPAIN|ES)$', caseSensitive: false)
      .hasMatch(row.text.trim())).firstOrNull;
  return (text: [name.text.trim(), streetText, postal.text.trim(), if (country != null) country.text.trim()]
      .join('\n'), postal: postal, pitch: pitch);
}

/// DHL Parcel Connect repeats the physical piece ID across the row of matrices.
/// The windows follow the destination block, even when it moves in the guide.
Future<({String? key, bool conflict})?> dhlMatrixPiece(LabelOcrFrame frame, LabelRegion guide, OcrTextLine postal,
    double pitch, {required Future<String?> Function(Uint8List, int, int) decode}) async {
  final uprightWidth = frame.rotation % 180 == 0 ? frame.width : frame.height;
  final uprightHeight = frame.rotation % 180 == 0 ? frame.height : frame.width;
  if (!pitch.isFinite || pitch < 4 || pitch > 100 || !guide.valid) {
    return null;
  }
  final x = guide.x * uprightWidth + postal.left;
  final y = guide.y * uprightHeight + postal.top + 11.7 * pitch;
  final keys = <String>{};
  for (final offset in [1.75, 8.45, 15.15]) {
    final center = x + offset * pitch;
    final radius = pitch * 4.2;
    final left = math.max(0, (center - radius).floor());
    final right = math.min(uprightWidth, (center + radius).ceil());
    final top = math.max(0, (y - radius).floor());
    final bottom = math.min(uprightHeight, (y + radius).ceil());
    final w = right - left, h = bottom - top;
    if (w < pitch * 4 || h < pitch * 4 || w > 640 || h > 640) {
      continue;
    }
    final pixels = Uint8List(w * h);
    try {
      for (var yy = 0; yy < h; yy++) {
        for (var xx = 0; xx < w; xx++) {
          final px = left + xx, py = top + yy;
          final index = switch (frame.rotation) {
            90 => (frame.height - 1 - px) * frame.bytesPerRow + py,
            180 => (frame.height - 1 - py) * frame.bytesPerRow + frame.width - 1 - px,
            270 => px * frame.bytesPerRow + frame.width - 1 - py,
            _ => py * frame.bytesPerRow + px,
          };
          pixels[yy * w + xx] = frame.bytes[index];
        }
      }
      final value = await decode(pixels, w, h);
      if (value != null && RegExp(r'^JVGL[0-9]{20}$').hasMatch(value)) {
        keys.add(value);
      }
    } finally {
      pixels.fillRange(0, pixels.length, 0);
    }
  }
  return (key: keys.length == 1 ? 'P:${keys.single}' : null, conflict: keys.length > 1);
}

/// ML Kit may return the sender, barcode caption and sorting office out of order.
String? spatialDepotRecipient(OcrTextObservation observation) {
  final lines = observation.lines;
  if (lines.length > 160 || lines.any((l) => !l.valid) ||
      !RegExp(r'\bC\s*[.,]\s*[O0]\s*[.,]?\s+[A-Z]', caseSensitive: false).hasMatch(observation.text)) {
    return null;
  }
  final postal = RegExp(r'^(?:0[1-9]|[1-4]\d|5[0-2])\d{3}(?:\s+(.+))?$');
  final street = RegExp(r'^(?:CALLE\b|C\s*/|AVENIDA\b|PLAZA\b|PASEO\b|CAMINO\b)',caseSensitive:false);
  final candidates = <String>{};
  for (final row in lines.where((l) => street.hasMatch(l.text.trim()))) {
    final h = row.height;
    final aligned = lines.where((l) => (l.left-row.left).abs() < h*1.6);
    final names = aligned.where((l) => l.top < row.top && l.bottom >= row.top-h*2 &&
        !RegExp(r'REMITENTE|DESTINATARIO|C[ÓO]DIGO|\d',caseSensitive:false).hasMatch(l.text) &&
        RegExp(r'\p{L}',unicode:true).hasMatch(l.text)).toList()..sort((a,b) => b.top.compareTo(a.top));
    if (names.isEmpty) continue;
    for (final line in aligned.where((l) => l.top >= row.bottom-h*.2 && l.top <= row.bottom+h*3)) {
      final match = postal.firstMatch(line.text.trim());
      if (match == null) continue;
      final depotBelow = lines.any((l) => l.top >= line.top && l.top <= line.bottom+h*3 &&
          RegExp(r'\bC\s*[.,]\s*[O0]\s*[.,]?',caseSensitive:false).hasMatch(l.text));
      if (!depotBelow) continue;
      final beside = lines.where((l) => l.left >= line.right-h*.1 && l.left <= line.right+h*9 &&
          (l.top-line.top).abs() <= h*.65 && RegExp(r'^\p{L}[\p{L}\s/.-]*$',unicode:true).hasMatch(l.text.trim())).toList();
      final city = match[1]?.trim() ?? (beside.length == 1 ? beside.single.text.trim() : null);
      if (city == null || city.isEmpty || RegExp(r'\d').hasMatch(city)) continue;
      candidates.add([names.first.text.trim(), row.text.trim(), '${line.text.trim().substring(0,5)} $city'].join('\n'));
    }
  }
  return candidates.length == 1 ? candidates.single : null;
}

/// A sorting-office row can follow the actual postcode in the recipient crop.
String? recipientAboveDepotLine(String raw) {
  if (raw.length > 16000) return null;
  final lines = raw.split(RegExp(r'\r?\n')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  final depot = RegExp(r'^\d{5,7}\s+C\s*[.,]\s*[O0]\s*[.,]?\s+[A-ZÁÉÍÓÚÜÑ]', caseSensitive: false);
  final postal = RegExp(r'^(?:0[1-9]|[1-4]\d|5[0-2])\d{3}\s+\p{L}', unicode: true);
  final streets = RegExp(r'^(?:CALLE\b|C\s*/|AVENIDA\b|AV\.?\s|PLAZA\b|PASEO\b|CAMINO\b)', caseSensitive: false);
  final indices = [for (var i = 0; i < lines.length; i++) if (postal.hasMatch(lines[i])) i];
  if (indices.length != 1) return null;
  final i = indices.single;
  if (i < 2 || i + 1 >= lines.length || !depot.hasMatch(lines[i+1]) ||
      !streets.hasMatch(lines[i-1]) || !RegExp(r'\p{L}', unicode: true).hasMatch(lines[i-2]) ||
      RegExp(r'^(?:DESTINATARIO|REMITENTE|ORIGEN|DESTINO)\b', caseSensitive: false).hasMatch(lines[i-2])) {
    return null;
  }
  return lines.sublist(i-2, i+1).join('\n');
}

/// Preserve a clearly printed floor/door or a wrapped street number rather
/// than losing the row between the street and the postcode. Other parsers
/// keep their existing behavior.
String guidedRecipientText(OcrTextObservation observation) {
  final text = DhlConnectSpatialBlock.clean(observation, recipientBlock: true);
  final lines = text.split(RegExp(r'\r?\n')).map((s) => s.trim())
      .where((s) => s.isNotEmpty).toList();
  if (lines.length > 160 || text.length > 16000) return text;
  final street = RegExp(r'^(?:CALLE\b|C\s*/|AVENIDA\b|AV\.?\s|AVDA\.?\s|PASEO\b|PLAZA\b|PZA\.?\s|CAMINO\b|CARRETERA\b|CTRA\.?\s|RONDA\b|TRAVES[IÍ]A\b)',
      caseSensitive: false);
  final streets = [for (var i = 0; i < lines.length; i++) if (street.hasMatch(lines[i])) i];
  final postal = RegExp(r'(?<![A-Z0-9])(?:0[1-9]|[1-4][0-9]|5[0-2])[0-9]{3}(?![A-Z0-9])',
      caseSensitive: false);
  final postals = [for (var i = 0; i < lines.length; i++) if (postal.hasMatch(lines[i])) i];
  if (streets.length != 1 || postals.length != 1) return text;
  final start = streets.single, end = postals.single;
  if (end <= start + 1 || end - start > 4) return text;
  final units = RegExp(r'^(?:\d{1,4}(?:\s|[ºª°.,/\-]|$)|PISO\b|PLANTA\b|PUERTA\b|PTA\b|ESC\b|ESCALERA\b|BLOQUE\b|PORTAL\b|BAJO\b|BAJA\b|LOCAL\b|ENTREPLANTA\b|DCHA\b|IZQ\b|IZDA\b)',
      caseSensitive: false);
  final extra = lines.sublist(start + 1, end);
  if (!extra.every((line) => units.hasMatch(line) &&
      !RegExp(r'REMITENTE|ORIGEN|SHIPMENT|TRACK|REFERENCE|HTTPS?://|@',
          caseSensitive: false).hasMatch(line))) {
    return text;
  }
  return [
    ...lines.take(start),
    lines.sublist(start, end).join(' · '),
    ...lines.skip(end),
  ].join('\n');
}

const _diagnosticBrandTokens = ['SCOOT', 'ECO', 'URBAN', 'PAQ', 'CORREOS', 'EXPRESS', 'CAI', 'NIAO', 'GLS', 'DHL', 'CTT', 'AMAZON'];
String _brandTokens(String text) {
  final upper = text.toUpperCase();
  final seen = [for (final t in _diagnosticBrandTokens) if (upper.contains(t)) t];
  return seen.isEmpty ? 'none' : seen.join(',');
}
