import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect, Offset;

import 'package:flutter/services.dart' show MethodChannel, PlatformException, MissingPluginException;
import 'label_ocr_session.dart';
import 'ocr_text_observation.dart';
import 'real_label_probe.dart';

typedef AmazonMatrix = ({Rect bounds, String? suffix, bool decoded});
typedef AmazonLabelRead = ({String recipient, String? suffix});

/// The upper-left matrix and address geometry must belong to the same capture.
abstract final class AmazonModel01 {
  static const name = 'Amazon · modelo 01';
  static const _channel = MethodChannel('riderbiz/label-layout');

  static final _reference = RegExp(r'^(?:ES\s*\d{6}\s*)?(\d{4})$', caseSensitive: false);
  static final _street = RegExp(r'^(?:CALLE\b|C\s*/|AVENIDA\b|AV\.?\s|PASEO\b|PLAZA\b|CAMINO\b)', caseSensitive: false);
  static final _postalOnly = RegExp(r'^\d{5}$');

  /// Decode the shipping reference and isolate the address on this same frame.
  static Future<AmazonLabelRead?> readCamera(LabelOcrFrame frame, OcrTextObservation address,
      String text, Future<OcrTextObservation> Function(LabelOcrFrame) recognize,
      {Future<AmazonMatrix?> Function(Uint8List, int, int)? locate,
       AmazonMatrix? earlyMatrix, void Function(Rect)? onLocated, void Function(String)? diagnostic}) async {
    final lines = address.lines;
    if (lines.length > 160 || lines.any((line) => !line.valid)) {
      diagnostic?.call('REAL_AMAZON_MATRIX result=invalid_lines');
      return null;
    }
    // Counts and flags only: never text, digits or coordinates.
    var tried = 0, located = 0, decoded = 0, refined = 0;
    void report(String result) => diagnostic?.call('REAL_AMAZON_MATRIX result=$result '
        'regions=$tried located=$located decoded=$decoded refined=$refined early=${earlyMatrix != null}');
    final width = frame.rotation % 180 == 0 ? frame.width : frame.height;
    final height = frame.rotation % 180 == 0 ? frame.height : frame.width;
    final streets = lines.where((line) => _street.hasMatch(line.text.trim())).toList();
    final regions = <Rect>[];
    if (streets.length == 1) {
      final row = streets.single;
      regions.add(Rect.fromLTRB(row.left - 8 * row.height, row.top - 5 * row.height,
          row.left + .5 * row.height, row.top + 3 * row.height));
    }
    // The combined ES reference is printed directly below the matrix. It can
    // anchor a small first search even when faint street text is fragmented.
    final printedRows = lines.where((row) => RegExp(r'^ES\s*\d{6}\s*\d{4}$', caseSensitive: false)
        .hasMatch(row.text.trim())).toList();
    Rect? referenceRegion;
    if (printedRows.length == 1) {
      final row = printedRows.single;
      final span = row.right - row.left;
      referenceRegion = Rect.fromLTRB(row.right - 1.16 * span, row.top - 1.3 * span,
          row.right + .3 * span, row.top + .08 * span);
      regions.add(referenceRegion);
    }
    // A dotted matrix can be transcribed as part of the street. This window
    // is in upright GUIDE coordinates and needs no recognized address anchor.
    regions.add(Rect.fromLTRB(0, 0, width * .54, height * .84));
    final viewport = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    for (final region in <Rect?>[if (earlyMatrix != null && streets.length <= 1) null, ...regions]) {
      tried++;
      var matrix = region == null ? earlyMatrix : await locateInRegion(frame, region, locate: locate);
      if (matrix == null) continue;
      located++;
      // A wide search window is downsampled before the native locator. When
      // the matrix is found there but its payload is not decoded, read the
      // same matrix again at full resolution in a tight window around it.
      if (matrix.suffix == null && region != null) {
        final retry = await locateInRegion(frame, matrix.bounds.inflate(matrix.bounds.longestSide * .35),
            locate: locate);
        if (retry?.suffix != null) {
          matrix = retry!;
          refined++;
        }
      }
      if (matrix.suffix != null) decoded++;
      final box = matrix.bounds;
      final printed = _printedReference(lines, box);
      if (region != null && region == referenceRegion && !printed.full) continue;
      final decodedSuffix = matrix.suffix;
      if (printed.digits.length > 1 ||
          (decodedSuffix != null && printed.digits.isNotEmpty && !printed.digits.contains(decodedSuffix))) {
        report('digit_conflict');
        return null;
      }
      // The locator may find a damaged matrix without decoding its payload.
      // Only a full ES shipping reference immediately under that matrix can substitute.
      final suffix = decodedSuffix ?? (printed.full ? printed.digits.singleOrNull : null);
      if (suffix == null) continue;

      final side = box.height;
      final column = Rect.fromLTRB(box.right + .01 * side, box.top - .28 * side,
          viewport.right, box.bottom + 1.2 * side).intersect(viewport);
      bool beside(OcrTextLine row) => row.left >= column.left - 1 &&
          row.left <= box.right + .75 * side && row.top >= column.top - 1 && row.top < column.bottom;
      bool anchoredStreet(OcrTextLine row) => beside(row) && _street.hasMatch(row.text.trim()) &&
          row.top >= box.top + .18 * side && row.top <= box.bottom + .25 * side;
      var rows = lines.where(beside).toList();
      var partial = rows.where(anchoredStreet).length == 1 ? _partialColumn(rows) : '';
      var recipient = rows.where(anchoredStreet).length == 1 ? _recipientColumn(rows) : '';
      final postalBand = Rect.fromLTRB(column.left, box.bottom + side * .22,
          math.min(column.right, column.left + side * 2.8), box.bottom + side * 1.06)
          .intersect(viewport);
      List<OcrTextLine>? focusedPostal;
      Future<void> recoverPostal() async {
        focusedPostal ??= await _recognizeRegion(frame, postalBand, recognize, enhance: true);
        final aligned = [...rows.where((row) => row.top < postalBand.top), ...focusedPostal!.where(beside)];
        recipient = _recipientColumn(aligned);
        if (recipient.isEmpty) {
          final improved = _partialColumn(aligned);
          if (improved.isNotEmpty && (partial.isEmpty || improved.split('\n').length > partial.split('\n').length)) {
            partial = improved;
          }
        }
      }
      if (recipient.isEmpty && partial.isNotEmpty && rows.where(anchoredStreet).length == 1) {
        final street = rows.singleWhere(anchoredStreet);
        final hasName = rows.any((row) => row.bottom <= street.top + street.height * .2 &&
            (row.left - street.left).abs() <= street.height * 1.6 &&
            RegExp(r"^[\p{L}][\p{L} .’'-]+$", unicode: true).hasMatch(row.text.trim()));
        if (hasName) await recoverPostal();
      }
      if (recipient.isEmpty) {
        rows = await _recognizeRegion(frame, column, recognize);
        if (rows.where(anchoredStreet).length == 1) {
          final retry = _partialColumn(rows);
          if (retry.split('\n').length > partial.split('\n').length || partial.isEmpty) partial = retry;
          recipient = _recipientColumn(rows);
          if (recipient.isEmpty) await recoverPostal();
        }
      }
      if (recipient.isNotEmpty || streets.any(anchoredStreet) || rows.any(anchoredStreet)) {
        onLocated?.call(box);
        report('matched');
        return (recipient: recipient.isEmpty ? partial : recipient, suffix: suffix);
      }
    }
    final fallback = await read(frame, address, text, locate: locate);
    report(fallback == null ? (located == 0 ? 'not_located' : decoded == 0 ? 'not_decoded' : 'no_address_column')
        : 'fallback_read');
    return fallback;
  }

  /// Reads pixels from this frame. Bounds returned here are in upright guide coordinates.
  static Future<AmazonMatrix?> locateInRegion(LabelOcrFrame frame, Rect region,
      {Future<AmazonMatrix?> Function(Uint8List, int, int)? locate}) async {
    final width = frame.rotation % 180 == 0 ? frame.width : frame.height;
    final height = frame.rotation % 180 == 0 ? frame.height : frame.width;
    final roi = region.intersect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));
    if (roi.shortestSide < 12) {
      return null;
    }
    final step = math.max(1, (roi.longestSide / 640).ceil());
    final w = roi.width.floor() ~/ step, h = roi.height.floor() ~/ step;
    if (w < 12 || h < 12) {
      return null;
    }
    final left = roi.left.floor(), top = roi.top.floor();
    final pixels = Uint8List(w * h);
    AmazonMatrix? matrix;
    try {
      for (var y = 0; y < h; y++) {
        if (frame.rotation == 0 && step == 1) {
          pixels.setRange(y * w, (y + 1) * w, frame.bytes, (top + y) * frame.bytesPerRow + left);
          continue;
        }
        for (var x = 0; x < w; x++) {
          pixels[y * w + x] = _luma(frame, left + x * step, top + y * step);
        }
      }
      matrix = await (locate ?? _locate)(pixels, w, h);
    } finally {
      pixels.fillRange(0, pixels.length, 0);
    }
    if (matrix == null) {
      return null;
    }
    final b = matrix.bounds;
    if (!b.isFinite || b.left < 0 || b.top < 0 || b.right > w || b.bottom > h) {
      return null;
    }
    final box = Rect.fromLTRB(left.toDouble() + b.left * step, top.toDouble() + b.top * step,
        left.toDouble() + b.right * step, top.toDouble() + b.bottom * step);
    if (box.shortestSide < 10 || box.width / box.height < .6 || box.width / box.height > 1.8) {
      return null;
    }
    return (bounds: box, suffix: matrix.suffix, decoded: matrix.decoded);
  }

  static Future<List<OcrTextLine>> _recognizeRegion(LabelOcrFrame frame, Rect roi,
      Future<OcrTextObservation> Function(LabelOcrFrame) recognize, {bool enhance = false}) async {
    final left = roi.left.ceil(), top = roi.top.ceil();
    final width = (roi.right.floor() - left) ~/ 2 * 2;
    final height = (roi.bottom.floor() - top) ~/ 2 * 2;
    if (width < 12 || height < 12) {
      return [];
    }
    final scale = (enhance || height < 230) && width <= 640 ? 2 : 1;
    final w = width * scale, h = height * scale;
    final bytes = Uint8List(w * h * 3 ~/ 2)..fillRange(w * h, w * h * 3 ~/ 2, 128);
    final crop = LabelOcrFrame(bytes: bytes, width: w, height: h, bytesPerRow: w,
        rotation: 0, format: LabelFrameFormat.nv21);
    try {
      // Measure each source pixel once, before magnification. A narrow range
      // on faded thermal paper needs contrast even on the first column pass.
      final histogram = Uint32List(256);
      for (var y = 0; y < height; y++) {
        final offset = y * scale * w;
        for (var x = 0; x < width; x++) {
          final value = _luma(frame, left + x, top + y);
          bytes[offset + x] = value;
          histogram[value]++;
        }
      }
      int percentile(int rank) {
        var sum = 0;
        for (var i = 0; i < 256; i++) {
          sum += histogram[i];
          if (sum > rank) return i;
        }
        return 255;
      }
      final low = percentile(width * height ~/ 100), high = percentile(width * height * 99 ~/ 100);
      final range = high - low;
      final stretch = range >= 8 && (enhance || range < 96);
      final lut = Uint8List.fromList(List.generate(256,
          (v) => stretch ? ((v - low) * 255 ~/ range).clamp(0, 255).toInt() : v));
      // Bilinear magnification in the small postal band preserves the edges of
      // faint digits. Other regions use the cheaper nearest-neighbor expansion.
      final interpolate = enhance && scale == 2;
      for (var y = 0; y < height; y++) {
        final offset = y * scale * w;
        var right = lut[bytes[offset + width - 1]];
        for (var x = width - 1; x >= 0; x--) {
          final v = lut[bytes[offset + x]];
          final leftValue = x == 0 ? v : lut[bytes[offset + x - 1]];
          bytes[offset + x * scale] = interpolate ? (3 * v + leftValue + 2) >> 2 : v;
          if (scale == 2) {
            bytes[offset + x * scale + 1] = interpolate ? (3 * v + right + 2) >> 2 : v;
          }
          right = v;
        }
        if (scale == 2 && !interpolate) bytes.setRange(offset + w, offset + 2 * w, bytes, offset);
      }
      if (interpolate) {
        // Fill odd rows while all source rows are still available. Then fill
        // even rows from bottom to top so the preceding source stays intact.
        for (var y = 0; y < height; y++) {
          final row = 2 * y * w, below = y + 1 < height ? row + 2 * w : row;
          for (var x = 0; x < w; x++) {
            bytes[row + w + x] = (3 * bytes[row + x] + bytes[below + x] + 2) >> 2;
          }
        }
        for (var y = height - 1; y > 0; y--) {
          final row = 2 * y * w;
          for (var x = 0; x < w; x++) {
            bytes[row + x] = (3 * bytes[row + x] + bytes[row - 2 * w + x] + 2) >> 2;
          }
        }
      }
      final result = await recognize(crop);
      if (result.lines.length > 160 || result.lines.any((row) => !row.valid)) {
        return [];
      }
      return [for (final r in result.lines) OcrTextLine(r.text,
          left: left.toDouble() + r.left / scale, top: top.toDouble() + r.top / scale,
          right: left.toDouble() + r.right / scale, bottom: top.toDouble() + r.bottom / scale)];
    } finally {
      crop.clear();
    }
  }

  static int _luma(LabelOcrFrame f, int x, int y) {
    final index = switch (f.rotation) {
      90 => (f.height-1-x)*f.bytesPerRow+y,
      180 => (f.height-1-y)*f.bytesPerRow+f.width-1-x,
      270 => x*f.bytesPerRow+f.width-1-y,
      _ => y*f.bytesPerRow+x,
    };
    return f.bytes[index];
  }

  static String _partialColumn(List<OcrTextLine> rows) {
    final streets = rows.where((row) => _street.hasMatch(row.text.trim())).toList();
    if (streets.length != 1) return '';
    final street = streets.single;
    final column = rows.where((row) => (row.left - street.left).abs() <= street.height * 1.6);
    final names = column.where((row) => row.bottom <= street.top + street.height * .2 &&
        RegExp(r"^[\p{L}][\p{L} .’'-]+$", unicode: true).hasMatch(row.text.trim()));
    final postalLine = RegExp(r"^(?:0[1-9]|[1-4][0-9]|5[0-2])[0-9]{3}(?:[ ,]+[\p{L}][\p{L} .’'-]*)?$", unicode: true);
    final postals = column.where((row) => row.top >= street.bottom &&
        postalLine.hasMatch(row.text.trim()));
    return [if (names.length == 1) names.single.text.trim(), street.text.trim(),
        if (postals.length == 1) postals.single.text.trim()].join('\n');
  }

  static String _recipientColumn(List<OcrTextLine> input) {
    if (input.length > 160 || input.any((l) => !l.valid)) return '';
    final lines = [...input]..sort((a,b) => a.top.compareTo(b.top));
    final streets = lines.where((l) => _street.hasMatch(l.text.trim())).toList();
    if (streets.length != 1) return '';
    final street = streets.single;
    final column = lines.where((l) => (l.left-street.left).abs() <= street.height*1.6);
    final names = column.where((l) => l.bottom <= street.top+street.height*.2 &&
        RegExp(r'\p{L}',unicode:true).hasMatch(l.text)).toList();
    if (names.isEmpty) return '';
    final below = column.where((l) => l.top >= street.bottom-street.height*.1).toList();
    final cp = RegExp(r'\b(?:0[1-9]|[1-4]\d|5[0-2])\d{3}\b');
    final postals = below.where((l) => cp.hasMatch(l.text)).toList();
    if (postals.length != 1) return '';
    final postal = postals.single;
    final code = cp.firstMatch(postal.text)![0]!;
    var city = postal.text.replaceFirst(cp,'').trim();
    if (city.isEmpty) {
      final cities = below.where((l) => l.bottom <= postal.top+street.height*.3 &&
          postal.top-l.bottom < street.height*2 && RegExp(r'^\p{L}',unicode:true).hasMatch(l.text.trim())).toList();
      if (cities.length != 1) return '';
      city = cities.single.text.trim();
    }
    if (code.startsWith('31')) city = city.replaceFirst(RegExp(r'[,\s]+NAVARRA$',caseSensitive:false),'');
    if (city.isEmpty || RegExp(r'\d').hasMatch(city)) return '';
    return [names.last.text.trim(),street.text.trim(),'$code $city'].join('\n');
  }

  static Future<AmazonLabelRead?> read(LabelOcrFrame frame, OcrTextObservation observation,
      String recipientText, {Future<AmazonMatrix?> Function(Uint8List, int, int)? locate}) async {
    final lines = observation.lines;
    if (lines.length > 160 || lines.any((line) => !line.valid)) return null;
    // The photos place locality/province ABOVE a standalone postal code.
    // Keep both in the recipient column and omit the left-hand reference.
    final streetRows = lines.where((line) => _street.hasMatch(line.text.trim())).toList();
    final postalRows = lines.where((line) => _postalOnly.hasMatch(line.text.trim())).toList();
    String? printedPlace;
    if (streetRows.length == 1 && postalRows.length == 1) {
      final street = streetRows.single, postal = postalRows.single;
      final column = lines.where((l) => (l.left - street.left).abs() <= street.height * 1.8 &&
          l.top < postal.top && l.bottom <= postal.bottom).toList()
          ..sort((a,b) => a.top.compareTo(b.top));
      if (column.length >= 3 && column.length <= 7 && column.last.top > street.top &&
          column.last.bottom >= postal.top - street.height * 2 &&
          (postal.left - street.left).abs() <= street.height * 1.8) {
        final city = column.last.text.trim();
        final cp = postal.text.trim();
        final cleanCity = cp.startsWith('31')
            ? city.replaceFirst(RegExp(r'[,\s]+NAVARRA$', caseSensitive: false), '') : city;
        if (cleanCity.isNotEmpty && !RegExp(r'\d').hasMatch(cleanCity)) {
          printedPlace = city;
          recipientText = [...column.take(column.length - 1).map((l) => l.text.trim()),
            '$cp $cleanCity'].join('\n');
        }
      }
    }
    final draft = RealLabelProbeParser.parse(recipientText, recipientBlock: true);
    if (!draft.hasAddress) return null;
    final fields = draft.fields;
    final name = fields['DESTINATARIO_CANDIDATO']?.toUpperCase();
    final names = lines.where((l) => l.text.trim().toUpperCase() == name).toList();
    final streets = lines.where((l) => fields['DIRECCION']?.split(' · ').first.toUpperCase() == l.text.trim().toUpperCase()).toList();
    final cp = RegExp('\\b${fields['CP']}\\b');
    final postals = lines.where((l) => cp.hasMatch(l.text)).toList();
    final locality = fields['LOCALIDAD']?.toUpperCase();
    final places = lines.where((line) {
      final printed = line.text.replaceFirst(cp, '').trim()
          .replaceAll(RegExp(r'^[,;:\-\s]+|[,;:\-\s]+$'), '');
      return printed.toUpperCase() == locality || (printedPlace != null && line.text.trim() == printedPlace);
    }).toList();
    if (names.length != 1 || streets.length != 1 || postals.length != 1 || places.length != 1) {
      return null;
    }
    final person = names.single, street = streets.single, postal = postals.single;
    final h = person.height;
    if (street.top < person.top + h * .6 || street.top > person.bottom + h * 6 ||
        postal.top < street.top + street.height * .6 || postal.top > street.bottom + h * 12 ||
        places.single.top < street.top + street.height * .6 ||
        (places.single.top - postal.top).abs() > h * 3) {
      return null;
    }
    final side = frame.rotation == 90 || frame.rotation == 270;
    final width = side ? frame.height : frame.width, height = side ? frame.width : frame.height;
    if (person.left < h || person.right > width || postal.bottom > height) return null;
    // Restrict decoding to the space just left of the name in this same crop.
    final left = math.max(0, (person.left - 12*h).floor());
    final right = math.min(width, (person.left + .4*h).ceil());
    final top = math.max(0, (person.top - 5*h).floor());
    final bottom = math.min(height, (person.bottom + 8*h).ceil());
    final w = right-left, rows = bottom-top;
    if (w < 12 || rows < 12 || w > 640 || rows > 640) return null;
    final pixels = Uint8List(w*rows);
    try {
      for (var y = 0; y < rows; y++) {
        for (var x = 0; x < w; x++) {
          pixels[y*w+x] = _luma(frame, left+x, top+y);
        }
      }
      final marker = await (locate ?? _locate)(pixels, w, rows);
      if (marker == null || marker.bounds.width < 5 || marker.bounds.height < 5) return null;
      final box = marker.bounds.shift(Offset(left.toDouble(), top.toDouble()));
      if (box.right > person.left + h*.4 || person.left-box.right > h*5 ||
          box.top > person.bottom || box.bottom < person.top ||
          box.width/box.height < .45 || box.width/box.height > 2.2) {
        return null;
      }
      final reference = _printedReference(lines, box);
      final printed = reference.digits;
      final completePrintedReference = reference.full;
      // A locator without a decoded payload needs the complete printed reference.
      if (!marker.decoded && !completePrintedReference) return null;
      final suffix = marker.suffix;
      if (printed.length > 1 || (suffix != null && printed.isNotEmpty && !printed.contains(suffix))) {
        return null;
      }
      return (recipient: recipientText, suffix: suffix ?? printed.firstOrNull);
    } finally {
      pixels.fillRange(0, pixels.length, 0);
    }
  }

  static ({Set<String> digits, bool full}) _printedReference(List<OcrTextLine> lines, Rect box) {
    final printed = <String>{};
    var completePrintedReference = false;
    final prefixes = lines.where((line) => RegExp(r'^ES\s*\d{6}$', caseSensitive: false).hasMatch(line.text.trim()));
    for (final line in lines) {
      if (line.top < box.bottom - .13*box.height || line.top > box.bottom + .5*box.height ||
          line.right < box.center.dx || line.right > box.right + .2*box.width ||
          line.left < box.left - .55*box.width || line.bottom > box.bottom + .8*box.height) {
        continue;
      }
      final value = line.text.trim();
      final match = _reference.firstMatch(value);
      if (match != null) {
        printed.add(match[1]!);
        if (value.toUpperCase().startsWith('ES') || prefixes.any((p) =>
            p.left >= box.left - box.width * .55 && p.right <= line.left + line.height * .2 &&
            line.left - p.right <= line.height && p.top <= line.bottom && p.bottom >= line.top)) {
          completePrintedReference = true;
        }
      }
    }
    return (digits: printed, full: completePrintedReference);
  }

  static Future<AmazonMatrix?> _locate(Uint8List pixels, int width, int height) async {
    try {
      final result = await _channel.invokeMapMethod<String, Object?>('locateMatrix', {
        'pixels': pixels, 'width': width, 'height': height,
      });
      final bounds = result?['bounds'];
      if (result == null || bounds is! List || bounds.length != 4) return null;
      final p = bounds.cast<double>();
      return (bounds: Rect.fromLTRB(p[0], p[1], p[2], p[3]),
          decoded: result['decoded'] == true, suffix: result['suffix'] as String?);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
