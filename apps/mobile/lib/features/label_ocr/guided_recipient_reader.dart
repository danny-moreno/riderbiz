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
import 'text_tracking.dart';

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
    void Function(List<TextMark>)? onMarks,
    int contextLongSide = guidedContextLongSide,
    bool amazonSeenOnLabel = false,
  }) async {
    final clock = Stopwatch()..start();
    final input = await GuidedRecipientInput.prepareOffThread(frame.bytes,
        width: frame.width, height: frame.height, rowStride: frame.bytesPerRow,
        rotation: frame.rotation, region: region, enhance: enhance, contextLongSide: contextLongSide);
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
        address = recipientSideOnly(await recognize(crop));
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
      // Danny, 01/12/2026: two Amazon labels were saved as DHL because the
      // DHL label lying beside them was in the picture. Only carrier marks of
      // the label being read count: the lines of the whole view in the same
      // column as its address. A mark elsewhere is another package.
      // The context image masks the recipient box, so its address lines are
      // never in it: the label is located by the box itself (upright pixels).
      final ctx = input.operatorContext;
      final upright = ctx.rotation == 90 || ctx.rotation == 270
          ? (w: ctx.height.toDouble(), h: ctx.width.toDouble())
          : (w: ctx.width.toDouble(), h: ctx.height.toDouble());
      final box = (left: region.x * upright.w, top: region.y * upright.h,
          right: region.right * upright.w, bottom: region.bottom * upright.h);
      final nearLines = context.lines.isEmpty ? const <OcrTextLine>[]
          : sameLabelLines(context, addressText, box: box, diagnostic: diagnostic);
      final nearText = context.lines.isEmpty
          ? sameLabelText(context, addressText) : nearLines.map((l) => l.text).join('\n');
      if (onMarks != null) {
        final rec = uprightSize(input.recipient.width, input.recipient.height, input.recipient.rotation);
        final framedSender = senderFramed(addressText, context);
        final marks = [
          if (!framedSender) ...addressMarks(address, region: region, width: rec.w, height: rec.h),
          ...operatorMarks(nearLines, width: upright.w, height: upright.h),
        ];
        diagnostic?.call('REAL_TRACKING marks=${marks.length} '
            'street=${marks.where((m) => m.kind == TextMarkKind.street).length} '
            'place=${marks.where((m) => m.kind == TextMarkKind.place).length} '
            'operator=${marks.where((m) => m.kind == TextMarkKind.operator).length} '
            'ms=${clock.elapsedMilliseconds}');
        onMarks(marks);
      }
      final brands = {
        ...OperatorEvidenceResolver.textBrands(nearText),
        // Test 02/12/2026: Correos Express showed «ePAQ24» around the box
        // but its logo was never read; that product line is its own.
        ...carrierLogoLines(nearLines.map((l) => l.text)).where((id) => id == 'correos_express'),
        // Test 02/12/2026: the product line was not always alone on its line.
        // «ePAQ24» anywhere in a line still names Correos Express («PAQUETE»
        // never matches: it needs the «24»).
        if ([...nearLines.map((l) => l.text), ...address.lines.map((l) => l.text)]
            .any((t) => _epaq.hasMatch(t))) 'correos_express',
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
      // Test 02/12/2026: an Amazon label lying on a DHL one was saved as
      // DHL; the DHL text below skipped the matrix search. Once this label
      // showed the Amazon logo, the matrix is always looked for.
      if (!attemptedAmazon && matchAmazon != null && (!clearlyOther || hasReference || amazonSeenOnLabel)) {
        amazonRead = await matchAmazon(crop, address, addressText);
      }
      // Test 01/12/2026: an Amazon label was saved as DHL because the DHL
      // label beside it fell inside the column searched for carrier marks.
      // The Amazon matrix is found inside the reading box itself, so it is
      // this label's own mark and wins over any text around the box; only
      // another carrier printed inside the box keeps the doubt.
      final boxBrands = carrierLogoLines(address.lines.map((l) => l.text));
      final amazonInBox = amazonRead != null && boxBrands.every((id) => id == 'amazon');
      // Same test: without its matrix in this frame, another carrier's text
      // around an Amazon label is not taken as its operator. The rider is
      // asked (Amazon offered first) instead of saving it for the other one.
      final aroundOnly = amazonSeenOnLabel && amazonRead == null &&
          boxBrands.isEmpty && brands.isNotEmpty && !brands.contains('amazon');
      if (aroundOnly) {
        diagnostic?.call('REAL_AMAZON_SEEN dropped_around=${brands.length}');
        brands.clear();
      }
      if (amazonInBox && brands.any((id) => id != 'amazon')) {
        diagnostic?.call('REAL_AMAZON_PRIORITY dropped=${brands.where((id) => id != 'amazon').length}');
      }
      final operatorText = amazonInBox ? '' : visibleOperatorBrands
          .where((brand) => brands.contains(brand.id))
          .map((brand) => brand.name)
          // A warehouse or platform printed on the label is only reported
          // beside the operator («GLS (Logisfashion)»).
          .followedBy(OperatorEvidenceResolver.originBrands(nearText)).join('\n');
      final match = amazonInBox || brands.every((id) => id == 'amazon') ? amazonRead : null;
      // GLS prints the recipient block without a postcode: the destination
      // postcode sits beside the big routing code. Only that postcode is
      // taken from outside the frame, and only on a GLS label.
      final glsText = match == null && brands.length == 1 && brands.contains('gls')
          // Never the sender's postcode (Logisfashion prints it just above).
          ? glsRecipientWithPostcode(addressText, recipientSideOnly(context), diagnostic: diagnostic) : null;
      final text = match?.recipient ?? glsText ?? addressText;
      // Danny, 27/11/2026: while framing, the box can hold only the sender's
      // block (close to the recipient's on CTT). When the whole view shows a
      // recipient heading, a postcode read in the box that is not in the
      // recipient's block is the sender's: the frame gives no address.
      if (senderFramed(addressText, context)) {
        diagnostic?.call('REAL_RECIPIENT_GUARD sender_framed=true');
        return TemplateOcrRead('', recipientBlock: true,
            operatorText: operatorText, operatorTextOnly: true, isCurrentAtUse: isCurrent);
      }
      final amazon = match != null;
      // The package code of this label only, never one of a label beside it.
      final printed = printedPieceKey(amazonInBox ? address.text : '$nearText\n${address.text}');
      final dhl = destination == null || aroundOnly ? null : await dhlMatrixPiece(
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
        parsingText: match == null ? (aroundOnly ? null : destination?.text) ?? depot ??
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
String _plainLine(String v) => v.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9ÑÁÉÍÓÚÜ]'), '');

/// Text of the label being read, taken from the whole view: the lines in
/// the column of its address (found by the address lines themselves), from
/// well above it (logos sit at the top) to a little below. Empty when the
/// address is not found in the view: then no mark of the view counts.
String sameLabelText(OcrTextObservation view, String addressText, {
  ({double left, double top, double right, double bottom})? box,
  void Function(String)? diagnostic,
}) {
  // No line geometry (some test doubles, other recognisers): nothing to
  // locate the label with, so the whole text is used as before.
  if (view.lines.isEmpty && view.text.length <= 16000) return view.text;
  return sameLabelLines(view, addressText, box: box, diagnostic: diagnostic).map((l) => l.text).join('\n');
}

/// The lines of [sameLabelText], with their position (for the tracking marks).
List<OcrTextLine> sameLabelLines(OcrTextObservation view, String addressText, {
  ({double left, double top, double right, double bottom})? box,
  void Function(String)? diagnostic,
}) {
  if (view.lines.length > 400 || addressText.length > 16000) return const [];
  final wanted = {
    for (final l in addressText.split(RegExp(r'\r?\n')))
      if (_plainLine(l).length >= 6) _plainLine(l),
  };
  final anchors = wanted.isEmpty ? <OcrTextLine>[] : view.lines.where((l) {
    if (!l.valid) return false;
    final p = _plainLine(l.text);
    return p.length >= 6 && wanted.any((w) => w == p || w.contains(p) || p.contains(w));
  }).toList();
  if (anchors.isEmpty) {
    // Test 01/12/2026: on the phone the context image masks the recipient
    // box, so no address line is ever found and no carrier mark counted.
    // The box itself locates the label: its column, from well above it
    // (logos sit at the top) to a little below.
    if (box == null || !(box.right > box.left && box.bottom > box.top)) return const [];
    final bw = box.right - box.left, bh = box.bottom - box.top;
    final kept = view.lines.where((l) {
      final cx = (l.left + l.right) / 2;
      return l.valid && cx >= box.left - bw * .6 && cx <= box.right + bw * .6 &&
          l.bottom >= box.top - bh * 3 && l.top <= box.bottom + bh * 1.5;
    }).toList();
    diagnostic?.call('REAL_SAME_LABEL anchor=box lines=${view.lines.length} kept=${kept.length}');
    return kept;
  }
  final left = anchors.map((l) => l.left).reduce((a, b) => a < b ? a : b);
  final right = anchors.map((l) => l.right).reduce((a, b) => a > b ? a : b);
  final top = anchors.map((l) => l.top).reduce((a, b) => a < b ? a : b);
  final bottom = anchors.map((l) => l.bottom).reduce((a, b) => a > b ? a : b);
  final h = anchors.map((l) => l.height).reduce((a, b) => a + b) / anchors.length;
  final w = right - left;
  bool near(OcrTextLine l) {
    final cx = (l.left + l.right) / 2;
    return l.valid && cx >= left - w * .6 && cx <= right + w * .6 &&
        l.bottom >= top - h * 35 && l.top <= bottom + h * 15;
  }
  return view.lines.where(near).toList();
}

/// Labels that print their blocks with a heading (CTT Express prints
/// «DESTINATARIO»; also Bring, ORLEN or Austrian Post in RB-RES-LBL-001):
/// only the recipient block is read. Test 27/11/2026: a CTT label framed
/// with its sender block above gave the sender's address. Without a heading
/// in the frame nothing changes (two postcodes still leave the reading in
/// doubt and nothing is saved).
OcrTextObservation recipientSideOnly(OcrTextObservation observation) {
  if (observation.lines.length > 160) return observation;
  final recipient = RegExp(r'^\s*(?:DESTINATARIO|DESTINO|ENTREGAR\s+A|CONSIGNEE|SHIP\s+TO|DELIVER\s+TO|EMPF[ÄA]NGER|DESTINATAIRE|ODBIORCA)\b',
      caseSensitive: false);
  final sender = RegExp(r'^\s*(?:REMITENTE|REMITE|ORIGEN|SENDER|SHIPPER|FROM|ABSENDER|EXP[ÉE]DITEUR|NADAWCA)\b',
      caseSensitive: false);
  final heads = observation.lines.where((l) => l.valid && recipient.hasMatch(l.text)).toList();
  if (heads.isEmpty) {
    // Only a sender heading in the frame: its block is never the address.
    final senders = observation.lines.where((l) => l.valid && sender.hasMatch(l.text)).toList();
    if (senders.length != 1) return observation;
    // Only its column (DHL prints «REMITENTE» beside the recipient) and only
    // down to the end of the sender's address: its postcode or country line,
    // at most 5 lines (Logisfashion prints «ORIGEN:» just above the GLS
    // recipient, in the same column).
    final head = senders.single;
    final cut = head.top - head.height * .3;
    final column = observation.lines.where((l) => l.valid && l.top >= cut &&
        l.left >= head.left - head.height * 2).toList()..sort((a, b) => a.top.compareTo(b.top));
    final block = <OcrTextLine>[];
    for (final l in column) {
      block.add(l);
      if (_postcode.hasMatch(l.text) && !RegExp(r'^\s*(?:ESPA[ÑN]A|SPAIN)\b', caseSensitive: false).hasMatch(l.text)) {
        // The country line right below the postcode belongs to the sender too.
        final next = column.skip(column.indexOf(l) + 1).firstOrNull;
        if (next != null && RegExp(r'^\s*(?:ESPA[ÑN]A|SPAIN)\s*$', caseSensitive: false).hasMatch(next.text)) block.add(next);
        break;
      }
      if (block.length >= 5) break;
    }
    final kept = observation.lines.where((l) => l.valid && !block.contains(l)).toList();
    if (kept.length == observation.lines.length) return observation;
    return OcrTextObservation(text: kept.map((l) => l.text).join('\n'), lines: kept);
  }
  if (heads.length != 1) return observation;
  final head = heads.single;
  final senderBelow = observation.lines
      .where((l) => l.valid && sender.hasMatch(l.text) && l.top > head.bottom)
      .map((l) => l.top)
      .fold<double?>(null, (a, b) => a == null || b < a ? b : a);
  final kept = observation.lines.where((l) => l.valid &&
      l.top >= head.top - head.height * .3 &&
      (senderBelow == null || l.top < senderBelow - head.height * .3)).toList()
    ..sort((a, b) => (a.top - b.top).abs() > a.height * .5 ? a.top.compareTo(b.top) : a.left.compareTo(b.left));
  if (kept.length == observation.lines.length) return observation;
  // The heading itself is not part of the address.
  final body = [
    for (final l in kept)
      if (identical(l, head))
        OcrTextLine(l.text.replaceFirst(recipient, '').replaceFirst(RegExp(r'^\s*[:.\-]\s*'), ''),
            left: l.left, top: l.top, right: l.right, bottom: l.bottom)
      else
        l,
  ].where((l) => l.text.trim().isNotEmpty).toList();
  return OcrTextObservation(text: body.map((l) => l.text).join('\n'), lines: body);
}

final _postcode = RegExp(r'(?<![A-Z0-9])(?:0[1-9]|[1-4][0-9]|5[0-2])[0-9]{3}(?![A-Z0-9])', caseSensitive: false);

/// Whether the reading box holds the sender's block: the whole view shows a
/// recipient heading, and the box's postcode is not in the recipient block.
bool senderFramed(String boxText, OcrTextObservation view) {
  if (boxText.length > 16000) return false;
  final recipientSide = recipientSideOnly(view);
  if (identical(recipientSide, view)) return false; // no heading in view
  final box = _postcode.allMatches(boxText).map((m) => m[0]!).toSet();
  final recipient = _postcode.allMatches(recipientSide.text).map((m) => m[0]!).toSet();
  if (box.isEmpty || recipient.isEmpty) return false;
  return box.intersection(recipient).isEmpty;
}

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
final _epaq = RegExp(r'E\s?-?\s?PA[QO0]\s?-?\s?24', caseSensitive: false);

String _brandTokens(String text) {
  final upper = text.toUpperCase();
  final seen = [for (final t in _diagnosticBrandTokens) if (upper.contains(t)) t];
  return seen.isEmpty ? 'none' : seen.join(',');
}
