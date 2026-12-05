import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:riderbiz_mobile/features/label_ocr/amazon_model_01.dart';
import 'package:drift/native.dart';
import 'package:riderbiz_mobile/data/local/capture_assignment_database.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';
import 'package:riderbiz_mobile/features/postal/postal_route_context.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/real_label_probe_main.dart' show CaptureCompletionDialog, OperatorMismatchDialog, ReaderHeader;
import 'package:riderbiz_mobile/features/capture_assignment/capture_assignment_controller.dart';
import 'package:riderbiz_mobile/features/capture_assignment/capture_assignment_store.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';
import 'package:riderbiz_mobile/features/label_models/label_model.dart';
import 'package:riderbiz_mobile/features/label_ocr/guided_recipient_geometry.dart';
import 'package:riderbiz_mobile/features/label_ocr/guided_recipient_input.dart';
import 'package:riderbiz_mobile/features/label_ocr/guided_recipient_overlay.dart';
import 'package:riderbiz_mobile/features/label_ocr/guided_recipient_reader.dart';
import 'package:riderbiz_mobile/features/label_ocr/label_ocr_session.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_text_observation.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';
import 'package:riderbiz_mobile/features/operator_identification/visual_logo_detector.dart';

LabelOcrFrame frame({int rotation = 0}) => LabelOcrFrame(
  bytes: Uint8List(32 * 24 * 3 ~/ 2)..fillRange(0, 32 * 24, 60),
  width: 32, height: 24, bytesPerRow: 32, rotation: rotation,
  format: LabelFrameFormat.nv21,
);

OcrTextObservation observation(String text) =>
    OcrTextObservation(text: text, lines: const []);

// Every blocked observation must stop before a storage call.
class _UnusedCaptureStore extends Fake implements CaptureAssignmentStore {}

void main() {
  test('no carrier visible: the chosen operator is never applied silently, only after the rider confirms it', () async {
    var now = 0;
    var sample = const TemplateOcrRead('');
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '', recognizeTemplateText: (_) async => sample,
      closePort: () async {}, clearFrame: (_) {}, rotationOf: (_) => 0,
      onChanged: () {}, nowMilliseconds: () => now, selectedOperator: () => 'Correos Express');
    addTearDown(session.dispose);
    Future<RealLabelProbeSnapshot> read(String text) async {
      now += 400;
      sample = TemplateOcrRead(text, recipientBlock: true, operatorTextOnly: true);
      await session.recognize(now);
      return session.latest!;
    }
    const address = 'PERSONA DE PRUEBA\nCALLE MAYOR 7\n31610 VILLAVA';
    await read(address);
    final second = await read(address);
    expect(second.operatorEvidence.isKnown, isFalse);
    final confirmed = second.withChosenOperator(OperatorEvidence.fromSelected('Correos Express')!);
    expect(confirmed.operatorEvidence.brand?.id, 'correos_express');
    expect(confirmed.operatorEvidence.label, 'Correos Express · elegido');
    expect(confirmed.accepted && confirmed.operatorRepeated, isTrue);
  });

  for (final rotation in [0, 90, 180, 270]) {
    for (final viewport in [const Size(390, 850), const Size(320, 568), const Size(844, 390)]) {
      test('visible guide matches the crop after cover rotation=$rotation viewport=$viewport', () {
        final upright = rotation % 180 == 0 ? const Size(1920, 1080) : const Size(1080, 1920);
        final view = GuidedRecipientGeometry(viewport, upright.aspectRatio, rotation);
        final region = view.regionFor(width: 1920, height: 1080, frameRotation: rotation)!;
        final scale = math.max(viewport.width / upright.width, viewport.height / upright.height);
        final dx = (viewport.width - upright.width * scale) / 2;
        final dy = (viewport.height - upright.height * scale) / 2;
        expect(region.x * upright.width * scale + dx, closeTo(view.frame.left, .001));
        expect(region.y * upright.height * scale + dy, closeTo(view.frame.top, .001));
        expect(region.width * upright.width * scale, closeTo(view.frame.width, .001));
        expect(region.height * upright.height * scale, closeTo(view.frame.height, .001));
        expect(region.valid, isTrue);
      });
    }
    test('recipient pixels and operator mask stay separate at rotation=$rotation', () {
      final source = frame(rotation: rotation);
      // Distinct rows/columns prove the crop is real, not a decorative overlay.
      for (var y = 0; y < 24; y++) {
        for (var x = 0; x < 32; x++) {
          source.bytes[y * 32 + x] = 1 + y * 3 + x;
        }
      }
      final original = Uint8List.fromList(source.bytes);
      final input = GuidedRecipientInput.prepare(source.bytes,
          width: 32, height: 24, rowStride: 32, rotation: rotation,
          region: const LabelRegion(.25, .25, .5, .5));
      expect(input.recipient.width, 16);
      expect(input.recipient.height, 12);
      // This centered half-frame maps to the same raw pixel rectangle at all rotations.
      for (var y = 0; y < 12; y++) {
        for (var x = 0; x < 16; x++) {
          expect(input.recipient.bytes[y * 16 + x], original[(y + 6) * 32 + x + 8]);
        }
      }
      for (var y = 0; y < 24; y++) {
        for (var x = 0; x < 32; x++) {
          expect(input.operatorContext.bytes[y * 32 + x],
              x >= 8 && x < 24 && y >= 6 && y < 18 ? 255 : original[y * 32 + x]);
        }
      }
      expect(source.bytes, orderedEquals(original));
      input.clear();
      expect(input.recipient.bytes.every((value) => value == 0), isTrue);
      expect(input.operatorContext.bytes.every((value) => value == 0), isTrue);
    });
  }

  for (final rotation in [0, 90, 180, 270]) {
    test('resized operator context matches source samples and rotated mask ($rotation)', () {
      const width = 1282, height = 90, stride = 1296;
      const region = LabelRegion(.13, .25, .44, .5);
      final bytes = Uint8List(stride * height * 3 ~/ 2);
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          bytes[y * stride + x] = (x + 7 * y) % 251;
        }
      }
      final input = GuidedRecipientInput.prepare(bytes, width: width, height: height,
        rowStride: stride, rotation: rotation, region: region);
      addTearDown(input.clear);
      final context = input.operatorContext;
      final raw = switch (rotation) {
        90 => (region.y, 1 - region.right, region.bottom, 1 - region.x),
        180 => (1 - region.right, 1 - region.bottom, 1 - region.x, 1 - region.y),
        270 => (1 - region.bottom, region.x, 1 - region.y, region.right),
        _ => (region.x, region.y, region.right, region.bottom),
      };
      final left = (raw.$1 * width).floor() ~/ 2 * 2;
      final right = ((raw.$3 * width).ceil() + 1) ~/ 2 * 2;
      final top = (raw.$2 * height).floor() ~/ 2 * 2;
      final bottom = ((raw.$4 * height).ceil() + 1) ~/ 2 * 2;
      expect(context.width, guidedContextLongSide);
      expect(context.height, (height * guidedContextLongSide / (width > height ? width : height)).floor() ~/ 2 * 2);
      final pixels = context.width * context.height;
      final expected = Uint8List(pixels * 3 ~/ 2)..fillRange(pixels, pixels * 3 ~/ 2, 128);
      for (var y = 0; y < context.height; y++) {
        final sy = y * height ~/ context.height;
        for (var x = 0; x < context.width; x++) {
          final sx = x * width ~/ context.width;
          final masked = sy >= top && sy < bottom && sx >= left && sx < right;
          expected[y * context.width + x] = masked ? 255 : bytes[sy * stride + sx];
        }
      }
      expect(context.bytes, orderedEquals(expected));
    });
  }

  test('mismatched preview rotation or aspect cannot read outside the guide', () {
    const view = GuidedRecipientGeometry(Size(390, 850), 9 / 16, 90);
    expect(view.regionFor(width: 1920, height: 1080, frameRotation: 0), isNull);
    expect(view.regionFor(width: 1440, height: 1080, frameRotation: 90), isNull);
    expect(view.sameView(const GuidedRecipientGeometry(Size(850, 390), 16 / 9, 0)), isFalse);
    expect(view.sameView(const GuidedRecipientGeometry(Size(390, 850), 9 / 16, 90)), isTrue);
  });

  test('padded NV21 rows are packed before cropping without changing the input', () {
    final bytes = Uint8List(36 * 24 * 3 ~/ 2)..fillRange(0, 36 * 24 * 3 ~/ 2, 240);
    for (var y = 0; y < 24; y++) {
      bytes.fillRange(y * 36, y * 36 + 32, 50);
    }
    final input = GuidedRecipientInput.prepare(bytes, width: 32, height: 24,
        rowStride: 36, rotation: 0, region: const LabelRegion(.25, .25, .5, .5));
    expect(input.recipient.bytes.take(16 * 12).every((v) => v == 50), isTrue);
    expect(bytes[35], 240);
    input.clear();
    expect(() => GuidedRecipientInput.prepare(Uint8List(5), width: 32,
        height: 24, rowStride: 32, rotation: 0,
        region: const LabelRegion(.25, .25, .5, .5)), throwsArgumentError);
  });

  test('operator context is bounded while small recipient text keeps native pixels', () {
    final bytes = Uint8List(1920 * 1080 * 3 ~/ 2);
    final input = GuidedRecipientInput.prepare(bytes, width: 1920, height: 1080,
        rowStride: 1920, rotation: 90, region: const LabelRegion(.25, .25, .5, .5));
    expect(input.recipient.width, 960);
    expect(input.recipient.height, 540);
    expect(input.operatorContext.width, guidedContextLongSide);
    expect(input.operatorContext.height, 1080 * guidedContextLongSide ~/ 1920 ~/ 2 * 2);
    input.clear();
  });

  test('recipient and operator use independent images from the same capture', () async {
    final buffers = <Uint8List>[];
    var calls = 0;
    final read = await GuidedRecipientReader.read(frame: frame(),
      region: const LabelRegion(.25, .25, .5, .5), enhance: false,
      isCurrent: () => true,
      recognize: (image) async {
        buffers.add(image.bytes);
        if (++calls == 1) {
          expect(image.width, 16);
          return observation('PERSONA DE PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA');
        }
        expect(image.width, 32);
        return observation('GLS\nParcel ID: PKG00001\nREMITENTE\nCALLE ORIGEN 99\n31001 PAMPLONA');
      },
    );
    expect(read.operatorText, 'GLS');
    expect(read.pieceKey, 'P:h${pieceFingerprint('P:PKG00001')}');
    expect(read.operatorTextOnly, isTrue);
    expect(read.text, isNot(contains('ORIGEN')));
    expect(read.parsingText, isNot(contains('31001')));
    expect(read.recipientBlock, isTrue);
    expect(buffers.every((b) => b.every((value) => value == 0)), isTrue);
  });

  test('a printed reference starts the matrix read while carrier OCR is pending', () async {
    final context = Completer<OcrTextObservation>();
    final started = Completer<void>();
    final work = GuidedRecipientReader.read(frame: frame(), region: const LabelRegion(.25, .25, .5, .5),
      enhance: false, isCurrent: () => true, recognizeContext: (_) => context.future,
      recognize: (_) async => OcrTextObservation(text: 'ES123456 8212', lines: const [
        OcrTextLine('ES123456 8212', left: 1, top: 1, right: 12, bottom: 5),
      ]),
      matchAmazon: (_, _, _) async {
        started.complete();
        return (recipient: 'Persona Prueba', suffix: '8212');
      });
    try {
      await started.future.timeout(const Duration(seconds: 3));
    } finally {
      context.complete(observation('DHL'));
    }
    final result = await work;
    // 01/12/2026: the matrix is inside the reading box, so it is this
    // label's own mark; DHL text around the box is a label beside it.
    expect(result.conflictingCarrier, false);
    expect(result.amazonModel01, true);
    expect(result.operatorText, isNot(contains('DHL')));
  });

  test('«ePAQ24» printed around the box identifies Correos Express (02/12/2026)', () async {
    final result = await GuidedRecipientReader.read(frame: frame(), region: const LabelRegion(.25, .25, .5, .5),
      enhance: false, isCurrent: () => true,
      recognizeContext: (_) async => OcrTextObservation(text: 'ePAQ24', lines: const [
        OcrTextLine('ePAQ24', left: 10, top: 2, right: 20, bottom: 5),
      ]),
      recognize: (_) async => observation('PERSONA DE PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA'));
    expect(result.operatorText, contains('Correos Express'));
  });

  test('«ePAQ24» inside a longer line still names Correos Express; «PAQUETE» never does', () async {
    Future<String> operatorOf(String line) async => (await GuidedRecipientReader.read(frame: frame(),
      region: const LabelRegion(.25, .25, .5, .5), enhance: false, isCurrent: () => true,
      recognizeContext: (_) async => OcrTextObservation(text: line, lines: [
        OcrTextLine(line, left: 10, top: 2, right: 20, bottom: 5),
      ]),
      recognize: (_) async => observation('PERSONA DE PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA'))).operatorText;
    expect(await operatorOf('93 - ePaq 24 Horas'), contains('Correos Express'));
    expect(await operatorOf('PAQUETE 1/1'), isNot(contains('Correos Express')));
  });

  test('an Amazon label lying on a DHL one is never saved as DHL (02/12/2026)', () async {
    var matrixTried = false;
    final result = await GuidedRecipientReader.read(frame: frame(), region: const LabelRegion(.25, .25, .5, .5),
      enhance: false, isCurrent: () => true, amazonSeenOnLabel: true,
      recognizeContext: (_) async => OcrTextObservation(text: 'DHL', lines: const [
        OcrTextLine('DHL', left: 10, top: 20, right: 16, bottom: 23),
      ]),
      recognize: (_) async => observation('PERSONA DE PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA'),
      matchAmazon: (_, _, _) async {
        matrixTried = true;
        return null;
      });
    expect(matrixTried, isTrue);
    expect(result.operatorText, isNot(contains('DHL')));
  });

  test('a carrier printed inside the box with the Amazon matrix keeps the doubt', () async {
    final result = await GuidedRecipientReader.read(frame: frame(), region: const LabelRegion(.25, .25, .5, .5),
      enhance: false, isCurrent: () => true, recognizeContext: (_) async => observation('DHL'),
      recognize: (_) async => OcrTextObservation(text: 'DHL\nES123456 8212', lines: const [
        OcrTextLine('DHL', left: 1, top: 1, right: 6, bottom: 4),
        OcrTextLine('ES123456 8212', left: 1, top: 6, right: 12, bottom: 9),
      ]),
      matchAmazon: (_, _, _) async => (recipient: 'Persona Prueba', suffix: '8212'));
    expect(result.amazonModel01, false);
    expect(result.conflictingCarrier, true);
  });

  test('a viewport change discards an in-flight crop without a partial result', () async {
    var current = true, calls = 0;
    Uint8List? held;
    await expectLater(GuidedRecipientReader.read(frame: frame(),
      region: const LabelRegion(.25, .25, .5, .5), enhance: false,
      isCurrent: () => current,
      recognize: (image) async {
        calls++;
        held = image.bytes;
        current = false;
        return observation('PERSONA DE PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA');
      },
    ), throwsStateError);
    expect(calls, 1);
    expect(held!.every((value) => value == 0), isTrue);
  });

  test('a late logo result cannot revive an obsolete recipient viewport', () async {
    var current = true;
    final logos = Completer<VisualLogoScan>();
    final session = RealLabelProbeSession<LabelOcrFrame>(
      recognizeText: (_) async => '',
      recognizeTemplateText: (_) async => TemplateOcrRead(
        'PERSONA DE PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA',
        recipientBlock: true, operatorTextOnly: true, operatorText: 'GLS',
        isCurrentAtUse: () => current),
      detectLogos: (_) => logos.future,
      closePort: () async {}, clearFrame: (f) => f.clear(),
      rotationOf: (f) => f.rotation, onChanged: () {},
    );
    addTearDown(session.dispose);
    final work = session.recognize(frame());
    await Future<void>.delayed(Duration.zero);
    current = false;
    logos.complete(const VisualLogoScan(performed: false));
    await work;
    expect(session.latest, isNull);
    expect(session.error, isNull);
  });

  test('guided OCR starts both readers before either result is available', () async {
    final address = Completer<OcrTextObservation>();
    final contextStarted = Completer<void>();
    final read = GuidedRecipientReader.read(frame: frame(),
      region: const LabelRegion(.25, .25, .5, .5), enhance: false, isCurrent: () => true,
      recognize: (_) => address.future,
      recognizeContext: (_) async {
        contextStarted.complete();
        return observation('GLS');
      });
    await contextStarted.future.timeout(const Duration(seconds: 3));
    address.complete(observation('PERSONA DE PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA'));
    expect((await read).operatorText, 'GLS');
  });

  test('sorting office below CTT recipient does not replace the delivery locality', () async {
    const address = 'PERSONA PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA';
    for (final marker in ['C.O.', 'C.0.']) {
      final raw = 'DESTINATARIO\n$address\n003102 $marker PAMPLONA N41\nESPAÑA';
      final result = await GuidedRecipientReader.read(frame: frame(),
          region: const LabelRegion(.25, .25, .5, .5), enhance: false, isCurrent: () => true,
          recognize: (_) async => observation(raw),
          recognizeContext: (_) async => observation('CTT Express'));
      expect(result.parsingText, address);
      final draft = RealLabelProbeParser.parse(result.parsingText!, recipientBlock: true);
      expect(draft.hasAddress, isTrue);
      expect(draft.fields['CP'], '31610');
      expect(draft.fields['LOCALIDAD']?.toUpperCase(), 'VILLAVA');
    }
    expect(recipientAboveDepotLine('31001 PAMPLONA\n$address\n003102 C.O. PAMPLONA'), isNull);
    expect(recipientAboveDepotLine('$address\nPUERTA 12'), isNull);
    expect(recipientAboveDepotLine('DESTINATARIO\nCALLE MAYOR 12\n31610 VILLAVA\n003102 C.O. PAMPLONA'), isNull);
  });

  test('Amazon 01 needs ordered recipient lines and a decoded matrix left of the name', () async {
    final image = LabelOcrFrame(bytes: Uint8List(200*180*3~/2), width: 200, height: 180,
        bytesPerRow: 200, rotation: 0, format: LabelFrameFormat.nv21);
    const text = 'ANA PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA';
    OcrTextObservation sample(double postalY) => OcrTextObservation(text: text, lines: [
      const OcrTextLine('ANA PRUEBA', left: 80, top: 45, right: 170, bottom: 55),
      const OcrTextLine('CALLE MAYOR 12', left: 45, top: 62, right: 171, bottom: 72),
      OcrTextLine('31610 VILLAVA', left: 42, top: postalY, right: 170, bottom: postalY+10),
    ]);
    const box = Rect.fromLTRB(30, 28, 62, 60);
    Future<AmazonMatrix?> matrix(Uint8List bytes, int width, int height) async =>
        (bounds: box, suffix: null, decoded: true);
    expect(await AmazonModel01.read(image, sample(82), text, locate: matrix), isNotNull);
    expect(await AmazonModel01.read(image, sample(20), text, locate: matrix), isNull);
    expect(await AmazonModel01.read(image, sample(82), text, locate: (_, _, _) async => null), isNull);
    expect(await AmazonModel01.read(image, sample(82), text, locate: (_, _, _) async =>
        (bounds: const Rect.fromLTRB(65, 30, 105, 60), suffix: '8212', decoded: true)), isNull);
    Future<AmazonLabelRead?> check(String printed, String? code, {bool decoded = true, double y = 62}) {
      final original = sample(82);
      final read = OcrTextObservation(text: text, lines: [...original.lines,
        OcrTextLine(printed, left: 24, top: y, right: 61, bottom: y + 8)]);
      return AmazonModel01.read(image, read, text, locate: (_, _, _) async =>
          (bounds: box, suffix: code, decoded: decoded));
    }
    expect((await check('', '8212'))?.suffix, '8212');
    expect((await check('9957', '9957'))?.suffix, '9957');
    expect((await check('ES123456 0012', null, decoded: false))?.suffix, '0012');
    expect(await check('9957', '8212'), isNull);
    expect(await check('8212', null, decoded: false), isNull);
    expect((await check('9957', null, y: 100))?.suffix, isNull);
    expect((await check('31610', null))?.suffix, isNull);
    final separateRows = OcrTextObservation(text: text, lines: const [
      OcrTextLine('Persona Prueba', left: 82, top: 35, right: 160, bottom: 45),
      OcrTextLine('Calle Mayor 12', left: 80, top: 63, right: 170, bottom: 73),
      OcrTextLine('ES123456 8212', left: 24, top: 62, right: 61, bottom: 70),
      OcrTextLine('Villava Navarra', left: 80, top: 90, right: 158, bottom: 100),
      OcrTextLine('31610', left: 80, top: 102, right: 110, bottom: 112),
    ]);
    final clean = await AmazonModel01.read(image, separateRows, text, locate: matrix);
    expect(clean?.suffix, '8212');
    expect(clean?.recipient, 'Persona Prueba\nCalle Mayor 12\n31610 Villava');
    image.clear();
  });

  test('a matrix found but not decoded is read again at full resolution around it', () async {
    final image = LabelOcrFrame(bytes: Uint8List(320*220*3~/2), width: 320, height: 220,
        bytesPerRow: 320, rotation: 0, format: LabelFrameFormat.nv21);
    final source = OcrTextObservation(text: 'CALLE MAYOR 12', lines: const [
      OcrTextLine('CALLE MAYOR 12', left: 140, top: 96, right: 245, bottom: 112),
    ]);
    var calls = 0;
    final lines = <String>[];
    final result = await AmazonModel01.readCamera(image, source, source.text,
        (_) async => observation(''), diagnostic: lines.add, locate: (_, w, h) async {
          calls++;
          // The first, wider search finds the matrix without its payload.
          return calls == 1
              ? (bounds: const Rect.fromLTRB(48, 30, 117, 100), suffix: null, decoded: false)
              : (bounds: Rect.fromLTWH(w * .15, h * .15, w * .7, h * .7), suffix: '8212', decoded: true);
        });
    expect(result?.suffix, '8212');
    expect(calls, 2);
    expect(lines.single, contains('result=matched'));
    expect(lines.single, contains('refined=1'));
    expect(lines.single, isNot(contains('8212')));
    image.clear();
  });

  test('matrix left of the street identifies Amazon even before a postcode is readable', () async {
    final image = LabelOcrFrame(bytes: Uint8List(320*220*3~/2), width: 320, height: 220,
        bytesPerRow: 320, rotation: 0, format: LabelFrameFormat.nv21);
    final source = OcrTextObservation(text: 'CALLE MAYOR 12', lines: const [
      OcrTextLine('CALLE MAYOR 12',left:140,top:96,right:245,bottom:112),
    ]);
    // Anchored crop starts at (12,16); the matrix is immediately left of the street.
    final result = await AmazonModel01.readCamera(image, source, source.text,
        (_) async => observation(''), locate: (_, _, _) async =>
        (bounds: const Rect.fromLTRB(48,30,117,100), suffix: '8212', decoded: true));
    expect(result?.suffix, '8212');
    expect(result?.recipient, 'CALLE MAYOR 12');
    var now = 0;
    final session = RealLabelProbeSession<int>(recognizeText: (_) async => '',
      recognizeTemplateText: (_) async => TemplateOcrRead('', brandId: 'amazon', amazonModel01: true,
          amazonSuffix: result!.suffix, recipientBlock: true, operatorTextOnly: true),
      closePort: () async {}, clearFrame: (_) {}, rotationOf: (_) => 0,
      onChanged: () {}, nowMilliseconds: () => now);
    addTearDown(session.dispose);
    final controller = CaptureAssignmentController(store: _UnusedCaptureStore(),
        loadId:'x', selectedOperator: () => 'CTT Express', onChanged: () {});
    addTearDown(controller.dispose);
    for (var i = 0; i < 3; i++) {
      now += 300;
      await session.recognize(i);
    }
    expect(controller.operatorIssue(session.latest!), CaptureAssignmentController.operatorMismatchMessage);
    expect(session.latest!.accepted, isFalse);
    await controller.observe(session.latest);
    expect(controller.count, 0);
    image.clear();
  });

  test('a matrix merged into the street OCR can still anchor the address and small postal band', () async {
    final image = LabelOcrFrame(bytes: Uint8List(480 * 220 * 3 ~/ 2), width: 480,
        height: 220, bytesPerRow: 480, rotation: 0, format: LabelFrameFormat.nv21);
    addTearDown(image.clear);
    const matrix = Rect.fromLTRB(45, 20, 145, 120);
    final noisy = OcrTextObservation(text: 'EB: Calle Mayor 12', lines: const [
      OcrTextLine('EB: Calle Mayor 12', left: 40, top: 78, right: 302, bottom: 98),
    ]);
    for (final suffix in ['8212', '9957']) {
      var passes = 0;
      final result = await AmazonModel01.readCamera(image, noisy, noisy.text, (crop) async {
        passes++;
        // The column and the smaller enhanced band are both doubled.
        final rows = passes == 1 ? const [
          OcrTextLine('Persona Prueba', left: 10, top: 46, right: 180, bottom: 70),
          OcrTextLine('Calle Mayor 12', left: 12, top: 162, right: 228, bottom: 194),
        ] : const [
          OcrTextLine('Villava Navarra', left: 12, top: 54, right: 150, bottom: 75),
          OcrTextLine('31610', left: 12, top: 82, right: 90, bottom: 102),
        ];
        return OcrTextObservation(text: '', lines: rows);
      }, locate: (_, _, _) async => (bounds: matrix, suffix: suffix, decoded: true));
      expect(passes, 2);
      expect(result?.recipient, 'Persona Prueba\nCalle Mayor 12\n31610 Villava');
      expect(result?.suffix, suffix);
    }
    final conflict = OcrTextObservation(text: noisy.text, lines: [...noisy.lines,
      const OcrTextLine('9957', left: 95, top: 128, right: 140, bottom: 143)]);
    expect(await AmazonModel01.readCamera(image, conflict, conflict.text,
        (_) async => throw StateError('Conflicting printed number'),
        locate: (_, _, _) async => (bounds: matrix, suffix: '8212', decoded: true)), isNull);
  });

  test('faint Amazon label with legible name and street needs one focused postal OCR call', () async {
    final image = LabelOcrFrame(bytes: Uint8List(480 * 220 * 3 ~/ 2), width: 480,
        height: 220, bytesPerRow: 480, rotation: 0, format: LabelFrameFormat.nv21);
    addTearDown(image.clear);
    for (var i = 0; i < 480 * 220; i++) {
      image.bytes[i] = i.isEven ? 178 : 190;
    }
    final address = OcrTextObservation(text: '', lines: const [
      OcrTextLine('Persona Prueba', left: 151, top: 23, right: 300, bottom: 36),
      OcrTextLine('Calle Mayor 12', left: 152, top: 81, right: 320, bottom: 101),
    ]);
    var calls = 0;
    final result = await AmazonModel01.readCamera(image, address, '', (crop) async {
      calls++;
      final levels = crop.bytes.take(crop.width * crop.height).toSet();
      expect(levels.reduce(math.max) - levels.reduce(math.min), greaterThan(100));
      return OcrTextObservation(text: '', lines: const [
        OcrTextLine('Villava Navarra', left: 12, top: 54, right: 150, bottom: 75),
        OcrTextLine('31610', left: 12, top: 82, right: 90, bottom: 102),
      ]);
    }, locate: (_, _, _) async => (bounds: const Rect.fromLTRB(45, 20, 145, 120),
        suffix: '8212', decoded: true));
    expect(calls, 1);
    expect(result?.recipient, 'Persona Prueba\nCalle Mayor 12\n31610 Villava');
    expect(result?.suffix, '8212');
    final withReference = OcrTextObservation(text: '', lines: [...address.lines,
      const OcrTextLine('ES123456 8212', left: 36, top: 125, right: 140, bottom: 138),
      const OcrTextLine('31610 Villava', left: 152, top: 154, right: 300, bottom: 170),
    ]);
    final recovered = await AmazonModel01.readCamera(image, withReference, '',
        (_) async => throw StateError('All recipient fields were read in the first pass'),
        locate: (_, _, _) async => (bounds: const Rect.fromLTRB(45, 20, 145, 120),
            suffix: null, decoded: false));
    expect(recovered?.suffix, '8212');
  });

  test('the previous matrix window reads the current parcel again with no second search', () async {
    final image = LabelOcrFrame(bytes: Uint8List(480 * 220 * 3 ~/ 2), width: 480,
        height: 220, bytesPerRow: 480, rotation: 0, format: LabelFrameFormat.nv21);
    addTearDown(image.clear);
    final address = OcrTextObservation(text: '', lines: const [
      OcrTextLine('Persona Prueba', left: 151, top: 23, right: 300, bottom: 36),
      OcrTextLine('Calle Mayor 12', left: 152, top: 81, right: 320, bottom: 101),
      OcrTextLine('31610 Villava', left: 152, top: 154, right: 300, bottom: 170),
    ]);
    const window = Rect.fromLTRB(20, 0, 175, 150);
    for (final digits in ['8212', '9957']) {
      final fresh = await AmazonModel01.locateInRegion(image, window, locate: (_, _, _) async =>
          (bounds: const Rect.fromLTRB(25, 20, 125, 120), suffix: digits, decoded: true));
      final result = await AmazonModel01.readCamera(image, address, '',
          (_) async => throw StateError('Unexpected OCR retry'), earlyMatrix: fresh,
          locate: (_, _, _) async => throw StateError('Unnecessary second decode'));
      expect(result?.suffix, digits);
    }
  });

  test('DHL Parcel Connect keeps the aligned address and decodes the piece below the guide', () async {
    final source = LabelOcrFrame(bytes: Uint8List(480 * 640 * 3 ~/ 2), width: 480, height: 640,
        bytesPerRow: 480, rotation: 0, format: LabelFrameFormat.nv21);
    addTearDown(source.clear);
    final address = OcrTextObservation(text: '', lines: const [
      OcrTextLine('31610 Villava', left: 56, top: 80, right: 174, bottom: 90),
      OcrTextLine('REMITENTE', left: 230, top: 12, right: 330, bottom: 22),
      OcrTextLine('Persona Prueba', left: 56, top: 52, right: 202, bottom: 62),
      OcrTextLine('Villava D 01º-D', left: 56, top: 66, right: 189, bottom: 76),
      OcrTextLine('SPAIN', left: 56, top: 94, right: 103, bottom: 104),
    ]);
    const guide = LabelRegion(.1, .25, .8, .33);
    Future<TemplateOcrRead> scan(String carrier, List<String?> codes) => GuidedRecipientReader.read(
        frame: source, region: guide, enhance: false, isCurrent: () => true,
        recognize: (_) async => address, recognizeContext: (_) async => observation(carrier),
        decodeDhl: (_, _, _) async => codes.removeAt(0));
    const a = 'JVGL00000000000000000001', b = 'JVGL00000000000000000002';
    final result = await scan('DHL PARCEL CONNECT', [a, a, null]);
    final fields = RealLabelProbeParser.parse(result.parsingText!, recipientBlock: true).fields;
    expect(fields['DESTINATARIO_CANDIDATO'], 'Persona Prueba');
    expect(fields['DIRECCION'], 'Villava D 01º-D');
    expect(fields['CP'], '31610');
    expect(fields['LOCALIDAD'], 'Villava');
    expect(result.pieceKey, 'P:$a');
    expect((await scan('DHL PARCEL CONNECT', [null, null, b])).pieceKey, 'P:$b');
    expect((await scan('DHL PARCEL CONNECT', [a, b, null])).pieceKey, isNull);
    expect((await scan('DHL PARCEL CONNECT', ['2LES31610+70000000', null, null])).pieceKey, isNull);
    expect((await scan('CTT Express', [])).pieceKey, isNull);
  });

  test('switching to CTT does not authorize a DHL label', () async {
    final draft = RealLabelProbeParser.parse(
        'ANA PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA', recipientBlock: true);
    RealLabelProbeSnapshot label(String carrier) => RealLabelProbeSnapshot(draft, true, 10, 300,
        operatorRepeated: true, operatorEvidence: OperatorEvidenceResolver.resolve(
          text: carrier, visualBrands: const [], templateBrands: const []));
    final controller = CaptureAssignmentController(store: _UnusedCaptureStore(), loadId: 'L',
        selectedOperator: () => 'CTT Express', onChanged: () {});
    addTearDown(controller.dispose);
    expect(controller.operatorIssue(label('CTT Express')), isNull);
    expect(controller.operatorIssue(label('DHL')), CaptureAssignmentController.operatorMismatchMessage);
    await controller.observe(label('DHL'));
    expect(controller.count, 0);
    expect(controller.needsRetry, isFalse);
  });

  test('CTT keeps postcode and locality in separate boxes on the destination row', () {
    final obs = OcrTextObservation(text: '003102 C.O. CENTRO', lines: const [
      OcrTextLine('CODIGO BULTO',left:170,top:25,right:240,bottom:35),
      OcrTextLine('ANA PRUEBA',left:12,top:25,right:110,bottom:35),
      OcrTextLine('CALLE MAYOR 12',left:12,top:40,right:145,bottom:50),
      OcrTextLine('VILLAVA',left:125,top:57,right:179,bottom:68),
      OcrTextLine('31610',left:12,top:58,right:66,bottom:69),
      OcrTextLine('003102 C.O. CENTRO',left:12,top:76,right:180,bottom:89),
    ]);
    expect(spatialDepotRecipient(obs), 'ANA PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA');
  });

  test('Amazon layout votes are independent of a retail logo and other carriers take priority', () async {
    var now = 0, layout = false, outside = 'Amazon';
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '',
      recognizeTemplateText: (_) async => TemplateOcrRead(
        'ANA PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA', recipientBlock: true,
        operatorTextOnly: true, operatorText: outside, brandId: layout ? 'amazon' : null,
        amazonModel01: layout),
      closePort: () async {}, clearFrame: (_) {}, rotationOf: (_) => 0,
      onChanged: () {}, nowMilliseconds: () => now);
    addTearDown(session.dispose);
    var selected = 'Amazon';
    final c = CaptureAssignmentController(store: _UnusedCaptureStore(), loadId: 'a',
        selectedOperator: () => selected, onChanged: () {});
    addTearDown(c.dispose);
    Future<RealLabelProbeSnapshot> read() async {
      now += 300;
      await session.recognize(now);
      return session.latest!;
    }
    await read();
    // Amazon identified (here by its name with Amazon chosen): the confirmed
    // address is enough; the 2D code only identifies the layout.
    expect(c.operatorIssue(await read()), isNull);
    layout = true;
    outside = '';
    expect((await read()).amazonModel01Confirmed, isFalse);
    final detected = await read();
    expect(c.operatorIssue(detected), isNull);
    expect(detected.pieceKey, isNull);
    selected = 'GLS';
    expect(c.operatorIssue(detected), CaptureAssignmentController.operatorMismatchMessage);
    outside = 'GLS';
    await read();
    final gls = await read();
    expect(gls.operatorEvidence.brand?.id, 'gls');
    expect(gls.amazonModel01Confirmed, isFalse);
  });

  test('guided units preserve the printed floor and door and reject mixed addresses', () {
    final text = guidedRecipientText(observation(
        'PERSONA DE PRUEBA\nCALLE MAYOR 12\nPISO 2 PUERTA B\n31610 VILLAVA'));
    final draft = RealLabelProbeParser.parse(text, recipientBlock: true);
    expect(draft.fields['DIRECCION'], 'CALLE MAYOR 12 · PISO 2 PUERTA B');
    expect(draft.fields['DESTINATARIO_CANDIDATO'], 'PERSONA DE PRUEBA');
    final mixed = guidedRecipientText(observation(
        'PERSONA DE PRUEBA\nCALLE MAYOR 12\nCALLE ORIGEN 99\n31610 VILLAVA'));
    expect(RealLabelProbeParser.parse(mixed, recipientBlock: true).ambiguous, isTrue);
  });

  testWidgets('a carrier missing from the rider list opens the new-operator form and continues', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final requested = <String>[];
    var added = false;
    bool? result;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(
      body: TextButton(onPressed: () async {
        result = await showDialog<bool>(context: context, barrierDismissible: false,
          builder: (_) => OperatorMismatchDialog(
            selected: 'GLS', detected: 'SEUR', detectedId: 'seur',
            operators: const [(id: 'G', name: 'GLS')],
            onSelect: (_) async {},
            onAddOperator: (name) async { requested.add(name); return added; },
          ));
      }, child: const Text('Lector'))))));
    await tester.tap(find.text('Lector'));
    await tester.pumpAndSettle();
    expect(find.textContaining('SEUR no está en tus operadores'), findsOneWidget);
    expect(find.text('Usar SEUR y continuar'), findsNothing);
    // Cancelled form: the notice stays and nothing is selected.
    await tester.tap(find.byKey(const Key('mismatch-add-operator')));
    await tester.pumpAndSettle();
    expect(requested, ['SEUR']);
    expect(result, isNull);
    expect(find.byKey(const Key('mismatch-add-operator')), findsOneWidget);
    // Saved form: the same reading continues.
    added = true;
    await tester.tap(find.byKey(const Key('mismatch-add-operator')));
    await tester.pumpAndSettle();
    expect(result, isTrue);
    expect(find.byKey(const Key('mismatch-add-operator')), findsNothing);
  });

  for (final manual in [false, true]) {
    testWidgets('operator change resumes scanning (dropdown=$manual)', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      String? selected;
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(
        body: Column(children: [const ReaderHeader(leading: SizedBox(), operatorValue: Text('GLS'), count: 8),
          TextButton(onPressed: () => showDialog<bool>(context: context,
          barrierDismissible: false, builder: (_) => OperatorMismatchDialog(
            selected: 'GLS', detected: 'DHL', detectedId: 'dhl', headerBottom: 150,
            operators: const [(id: 'D', name: 'DHL'), (id: 'M', name: 'MRW')],
            onSelect: (id) async { selected = id; },
          )), child: const Text('Lector'))]),
      ))));
      final header = find.byType(ReaderHeader, skipOffstage: false);
      final before = tester.getRect(header);
      await tester.tap(find.text('Lector'));
      await tester.pumpAndSettle();
      expect(find.text(CaptureAssignmentController.operatorMismatchMessage), findsOneWidget);
      expect(header, findsOneWidget);
      expect(tester.getRect(header), before);
      expect(find.text('Seleccionado'), findsOneWidget);
      expect(find.text('En la etiqueta'), findsOneWidget);
      expect(find.byIcon(Icons.warning_rounded), findsOneWidget);
      final primary = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Usar DHL y continuar'));
      expect(primary.style!.backgroundColor!.resolve({}), const Color(0xFFC1F019));
      expect(find.text('MRW'), findsNothing);
      if (manual) {
        await tester.tap(find.text('Elegir otro operador'));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.text('MRW')).dy,
          greaterThan(tester.getBottomLeft(find.text('Elegir otro operador')).dy));
        await tester.ensureVisible(find.text('MRW'));
        await tester.tap(find.text('MRW'));
      } else {
        await tester.tap(find.text('Usar DHL y continuar'));
      }
      await tester.pumpAndSettle();
      expect(selected, manual ? 'M' : 'D');
      expect(find.byType(OperatorMismatchDialog), findsNothing);
    });
  }

  test('fresh matching frames identify a piece at a shared destination', () async {
    var piece = 'P:ABC12345', now = 0;
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '',
      recognizeTemplateText: (_) async => TemplateOcrRead(
        'PERSONA DE PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA',
        recipientBlock: true, operatorTextOnly: true, operatorText: 'GLS', pieceKey: piece),
      closePort: () async {}, clearFrame: (_) {}, rotationOf: (_) => 0,
      onChanged: () {}, nowMilliseconds: () => now,
    );
    addTearDown(session.dispose);
    Future<void> read() async { now += 300; await session.recognize(now); }
    await read();
    expect(session.latest!.pieceKey, isNull);
    await read();
    expect(session.latest!.pieceKey, piece);
    piece = 'P:ABC22345';
    await read();
    expect(session.latest!.readingPiece, isTrue);
    await read();
    expect(session.latest!.pieceKey, piece);
    session.clear();
    await read();
    expect(session.latest!.pieceKey, isNull);
  });

  test('explicit piece and indexed shipment markings exclude ambiguous references', () {
    expect(printedPieceKey('ID de bulto: ABC12345'), 'P:h${pieceFingerprint('P:ABC12345')}');
    expect(printedPieceKey('Expedición: ENV12345\nBulto 01/02'), 'S:h${pieceFingerprint('S:ENV12345:1')}');
    expect(printedPieceKey('Expedición: ENV12345\n2/2'), 'S:h${pieceFingerprint('S:ENV12345:2')}');
    for (final text in ['Expedición: ENV12345', '1/2', '31610 VILLAVA',
        'ID bulto: ABC12345\nID bulto: ABC22345', 'Expedición: ENV12345\n3/2']) {
      expect(printedPieceKey(text), isNull);
    }
  });

  test('A–B–A persists 1–2–2 across reopening; missing ID requires a decision', () async {
    final db = CaptureAssignmentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = CaptureAssignmentStore(database: db, catalog: riderbizNavarraPostalCatalog);
    final load = await store.activeLoad();
    final place = riderbizNavarraPostalCatalog.lookup('ES', '31610')
        .firstWhere((p) => p.id == 'es-gdp-entidad-894');
    await store.saveZone(name: 'A', placeKeys: {capturePlaceKey(place)});
    final draft = RealLabelProbeParser.parse('Persona de Prueba\nCalle Mayor 7 01°-D\n31610 Villava\nSPAIN',
        recipientBlock: true, postalCatalog: riderbizNavarraPostalCatalog, countryCode: 'ES');
    RealLabelProbeSnapshot sample(String? key) => RealLabelProbeSnapshot(draft, true, 10, 400,
        operatorRepeated: true, pieceKey: key, operatorEvidence: OperatorEvidenceResolver.resolve(
          text: 'GLS', visualBrands: const [], templateBrands: const []));
    Future<CaptureAssignmentController> reader() async => CaptureAssignmentController(
      store: store, loadId: load.id, selectedOperator: () => 'GLS', onChanged: () {},
      count: await store.count(load.id), knownPieces: await store.knownPieces(load.id));
    var controller = await reader();
    final a = sample('S:ENV12345:1'), b = sample('S:ENV12345:2');
    await controller.observe(a);
    expect(controller.count, 1);
    await controller.observe(a);
    expect(controller.count, 1);
    await controller.observe(b);
    expect(controller.count, 2);
    controller.dispose();
    controller = await reader();
    addTearDown(controller.dispose);
    await controller.observe(a);
    expect(controller.isKnownPiece(a), isTrue);
    expect(controller.count, 2);
    final unknown = sample(null);
    await controller.observe(unknown);
    expect(controller.count, 2);
    expect(controller.canRegisterAnother(unknown), isTrue);
    await Future.wait([controller.registerAnother(unknown), controller.registerAnother(unknown)]);
    expect(await store.count(load.id), 3);
    final possibleReread = sample('P:ABC12345');
    await controller.observe(possibleReread);
    expect(controller.canRegisterAnother(possibleReread), isTrue);
    expect(await store.count(load.id), 3);
  });

  test('first CTT without ID saves automatically after switching operator, once', () async {
    final db = CaptureAssignmentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = CaptureAssignmentStore(database: db, catalog: riderbizNavarraPostalCatalog);
    final load = await store.activeLoad();
    final place = riderbizNavarraPostalCatalog.lookup('ES', '31610')
        .firstWhere((p) => p.id == 'es-gdp-entidad-894');
    await store.saveZone(name: 'A', placeKeys: {capturePlaceKey(place)});
    final draft = RealLabelProbeParser.parse('Persona Prueba\nCalle Mayor 12\n31610 Villava',
        recipientBlock: true, postalCatalog: riderbizNavarraPostalCatalog, countryCode: 'ES');
    RealLabelProbeSnapshot label(String brand) => RealLabelProbeSnapshot(draft, true, 8, 300,
        operatorRepeated: true, operatorEvidence: OperatorEvidenceResolver.resolve(
            text: brand, visualBrands: const [], templateBrands: const []));
    var selection = 'DHL';
    final c = CaptureAssignmentController(store: store, loadId: load.id, onChanged: () {},
        selectedOperator: () => selection);
    addTearDown(c.dispose);
    await c.observe(label('DHL'));
    expect(c.count, 1);
    final ctt = label('CTT Express');
    expect(c.operatorIssue(ctt), CaptureAssignmentController.operatorMismatchMessage);
    await c.observe(ctt);
    expect(c.count, 1);
    selection = 'CTT Express';
    await c.observe(ctt);
    await c.observe(label('CTT Express'));
    expect(c.count, 2);
    expect(await store.count(load.id), 2);
  });

  test('Amazon 8212, 9957 and 8212 again leave two parcels at one destination', () async {
    final db = CaptureAssignmentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = CaptureAssignmentStore(database: db, catalog: riderbizNavarraPostalCatalog);
    final load = await store.activeLoad();
    final place = riderbizNavarraPostalCatalog.lookup('ES', '31610')
        .firstWhere((p) => p.id == 'es-gdp-entidad-894');
    await store.saveZone(name: 'A', placeKeys: {capturePlaceKey(place)});
    var now = 0, digits = '8212', number = '12';
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '', closePort: () async {}, clearFrame: (_) {},
      rotationOf: (_) => 0, onChanged: () {}, nowMilliseconds: () => now,
      postalCatalog: riderbizNavarraPostalCatalog, countryCode: 'ES',
      recognizeTemplateText: (_) async => TemplateOcrRead(
          'PERSONA DE PRUEBA\nCALLE MAYOR $number\n31610 VILLAVA',
          recipientBlock: true, operatorTextOnly: true, brandId: 'amazon',
          amazonModel01: true, amazonSuffix: digits));
    addTearDown(session.dispose);
    Future<CaptureAssignmentController> reader() async => CaptureAssignmentController(
        store: store, loadId: load.id, selectedOperator: () => 'Amazon', onChanged: () {},
        count: await store.count(load.id), knownPieces: await store.knownPieces(load.id));
    var controller = await reader();
    Future<void> scan(String next) async {
      digits = next;
      for (var i = 0; i < 3; i++) {
        now += 300;
        await session.recognize(now);
      }
      final s = session.latest!;
      expect(s.amazonModel01Confirmed, isTrue);
      expect(s.pieceKey, isNotNull);
      await controller.observe(s);
    }
    await scan('8212');
    expect(controller.count, 1);
    await scan('9957');
    expect(controller.count, 2);
    controller.dispose();
    controller = await reader();
    addTearDown(controller.dispose);
    await scan('8212');
    expect(controller.count, 2);
    final parcels = await db.select(db.captureParcels).get();
    expect(parcels.map((p) => p.addressFingerprint).toSet(), hasLength(1));
    number = '24';
    await scan('8212');
    expect(controller.count, 3);
  });

  RealLabelProbeSnapshot partialDhl() {
    final draft = RealLabelProbeParser.parse('Persona Prueba\nCalle Mayor 12', recipientBlock: true);
    final evidence = OperatorEvidenceResolver.resolve(text: 'DHL', visualBrands: const [], templateBrands: const []);
    return RealLabelProbeSnapshot(draft, false, 200, null, operatorEvidence: evidence,
        operatorRepeated: true, reviewPieceKey: 'P:test-01');
  }

  testWidgets('the completion window requests only unread fields and returns the confirmed capture', (tester) async {
    final source = partialDhl();
    expect(source.completionFields, ['CP', 'LOCALIDAD']);
    final tracker = IncompleteCapturePrompt();
    expect(tracker.observe(source, 0), isFalse);
    expect(tracker.observe(source, 300), isFalse);
    expect(tracker.observe(source, 1600), isTrue);
    final route = PostalRouteContext(countryCode: 'ES');
    RealLabelProbeSnapshot? result;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(
      body: TextButton(onPressed: () async {
        result = await showDialog<RealLabelProbeSnapshot>(context: context, builder: (_) =>
            CaptureCompletionDialog(capture: source, catalog: riderbizNavarraPostalCatalog, route: route));
      }, child: const Text('Completar datos')),
    ))));
    await tester.tap(find.text('Completar datos'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(2));
    // DEC-2026-008: the recipient's name is never shown or kept.
    expect(find.textContaining('Persona Prueba'), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('CP')), '31610');
    await tester.enterText(find.byKey(const ValueKey('LOCALIDAD')), 'Villava');
    await tester.tap(find.text('Confirmar lectura'));
    await tester.pumpAndSettle();
    expect(find.byType(CaptureCompletionDialog), findsNothing);
    expect(result!.draft.fields['DIRECCION'], 'Calle Mayor 12');
    expect(result!.pieceKey, 'P:test-01');
    expect(tracker.observe(result, 2000), isFalse);
  });

  test('repeating a manually completed package saves it once', () async {
    final db = CaptureAssignmentDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = CaptureAssignmentStore(database: db, catalog: riderbizNavarraPostalCatalog);
    final load = await store.activeLoad();
    final place = riderbizNavarraPostalCatalog.lookup('ES', '31610')
        .firstWhere((p) => p.id == 'es-gdp-entidad-894');
    await store.saveZone(name: 'A', placeKeys: {capturePlaceKey(place)});
    final controller = CaptureAssignmentController(store: store, loadId: load.id, selectedOperator: () => 'DHL',
        onChanged: () {});
    addTearDown(controller.dispose);
    final capture = partialDhl().complete({'CP': '31610', 'LOCALIDAD': 'Villava'},
        riderbizNavarraPostalCatalog, PostalRouteContext(countryCode: 'ES'));
    await controller.observe(capture);
    await controller.observe(capture);
    expect(await store.count(load.id), 1);
  });

  test('Amazon tolerates a blurry frame only for the same live package', () async {
    const address = 'PERSONA DE PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA';
    var now = 0;
    var sample = const TemplateOcrRead('');
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '', recognizeTemplateText: (_) async => sample,
      closePort: () async {}, clearFrame: (_) {}, rotationOf: (_) => 0,
      onChanged: () {}, nowMilliseconds: () => now);
    addTearDown(session.dispose);
    Future<RealLabelProbeSnapshot> read(String? suffix, {int delay = 300}) async {
      now += delay;
      sample = suffix == null ? const TemplateOcrRead('') : TemplateOcrRead(address,
          brandId: 'amazon', amazonModel01: true, amazonSuffix: suffix,
          recipientBlock: true, operatorTextOnly: true);
      await session.recognize(now);
      return session.latest!;
    }
    expect((await read('8212')).pieceKey, isNull);
    expect((await read(null)).accepted, isFalse);
    final a = await read('8212');
    expect(a.accepted && a.operatorRepeated, isTrue);
    expect(a.amazonPieceSuffix, '8212');
    expect((await read('9957')).pieceKey, isNull);
    await read(null);
    expect((await read('8212')).pieceKey, isNull);
    await read(null);
    expect((await read('8212', delay: 3001)).pieceKey, isNull);
  });

  test('Amazon digits survive one misread between two equal reads, but a lone read never counts', () async {
    const address = 'PERSONA DE PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA';
    var now = 0;
    var sample = const TemplateOcrRead('');
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '', recognizeTemplateText: (_) async => sample,
      closePort: () async {}, clearFrame: (_) {}, rotationOf: (_) => 0,
      onChanged: () {}, nowMilliseconds: () => now);
    addTearDown(session.dispose);
    Future<RealLabelProbeSnapshot> read(String suffix, {int delay = 300}) async {
      now += delay;
      sample = TemplateOcrRead(address, brandId: 'amazon', amazonModel01: true,
          amazonSuffix: suffix, recipientBlock: true, operatorTextOnly: true);
      await session.recognize(now);
      return session.latest!;
    }
    expect((await read('8212')).pieceKey, isNull);
    expect((await read('8217')).pieceKey, isNull);
    final confirmed = await read('8212');
    expect(confirmed.amazonModel01Confirmed, isTrue);
    expect(confirmed.amazonPieceSuffix, '8212');
    session.clear();
    now += 10000;
    expect((await read('8212')).pieceKey, isNull);
    expect((await read('8217')).pieceKey, isNull);
    expect((await read('8219')).pieceKey, isNull);
    expect((await read('9957')).pieceKey, isNull);
  });

  test('Amazon identity follows address and postal code; name noise never matters, digits and place do', () async {
    var now = 0;
    var sample = const TemplateOcrRead('');
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '', recognizeTemplateText: (_) async => sample,
      closePort: () async {}, clearFrame: (_) {}, rotationOf: (_) => 0,
      onChanged: () {}, nowMilliseconds: () => now);
    addTearDown(session.dispose);
    Future<RealLabelProbeSnapshot> read(String suffix, String address) async {
      now += 300;
      sample = TemplateOcrRead(address, brandId: 'amazon', amazonModel01: true,
          amazonSuffix: suffix, recipientBlock: true, operatorTextOnly: true);
      await session.recognize(now);
      return session.latest!;
    }
    const clean = 'ANA PRUEBA\nCALLE ULZAMA 23 1D\n31610 VILLAVA';
    const otherName = 'ANA PRUEVA\nCALLE ULZAMA 23 1D\n31610 VILLAVA';
    const noisyStreet = 'ANA PRUEBA\nCALLE ULZANA 23 1D\n31610 VILLAVA';
    final first = await read('8212', clean);
    expect(first.pieceKey, isNull);
    final second = await read('8212', otherName);
    expect(second.pieceKey, isNotNull);
    final third = await read('8212', noisyStreet);
    expect(third.pieceKey, second.pieceKey);
    // Another package for the same destination: different digits, own identity.
    expect((await read('9957', clean)).pieceKey, isNull);
    final otherAgain = await read('9957', otherName);
    expect(otherAgain.pieceKey, isNotNull);
    expect(otherAgain.pieceKey, isNot(second.pieceKey));
    // A different floor or another place never reuses an identity.
    now += 10000;
    session.clear();
    await read('8212', clean);
    expect((await read('8212', 'ANA PRUEBA\nCALLE ULZAMA 23 2D\n31610 VILLAVA')).pieceKey, isNull);
    now += 10000;
    session.clear();
    await read('8212', clean);
    expect((await read('8212', 'ANA PRUEBA\nCALLE ULZAMA 23 1D\n31001 PAMPLONA')).pieceKey, isNull);
  });

  test('a known Amazon piece is recognised despite street OCR noise, never with other digits, floor or place', () {
    const key = 'A:["CALLE ULZAMA 23 1D","31610","es-gdp-entidad-894","8212"]';
    final controller = CaptureAssignmentController(
      store: _UnusedCaptureStore(), loadId: 'LOAD', onChanged: () {}, knownPieces: {('amazon', key)});
    addTearDown(controller.dispose);
    final draft = RealLabelProbeParser.parse(
      'PERSONA DE PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA', recipientBlock: true);
    bool known(String piece) => controller.isKnownPiece(RealLabelProbeSnapshot(draft, true, 5, 300,
        operatorRepeated: true, pieceKey: piece,
        operatorEvidence: OperatorEvidenceResolver.resolve(text: '', visualBrands: const ['amazon'])));
    expect(known(key), isTrue);
    expect(known('A:["CALLE ULZANA 23 1D","31610","es-gdp-entidad-894","8212"]'), isTrue);
    expect(known('A:["CALLE ULZAMA 23 2D","31610","es-gdp-entidad-894","8212"]'), isFalse);
    expect(known('A:["CALLE ULZAMA 23 1D","31610","es-gdp-entidad-894","9957"]'), isFalse);
    expect(known('A:["CALLE ULZAMA 23 1D","31001","es-gdp-entidad-894","8212"]'), isFalse);
  });

  test('a street letter misread in one frame is outvoted by the other frames of the same label', () async {
    var now = 0;
    var sample = const TemplateOcrRead('');
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '', recognizeTemplateText: (_) async => sample,
      closePort: () async {}, clearFrame: (_) {}, rotationOf: (_) => 0,
      onChanged: () {}, nowMilliseconds: () => now);
    addTearDown(session.dispose);
    Future<RealLabelProbeSnapshot> read(String street) async {
      now += 300;
      sample = TemplateOcrRead('ANA PRUEBA\n$street\n31610 VILLAVA', brandId: 'amazon', amazonModel01: true,
          amazonSuffix: '8212', recipientBlock: true, operatorTextOnly: true);
      await session.recognize(now);
      return session.latest!;
    }
    final first = await read('CALLE ULZAMA 23 1D');
    final good = first.draft.fields['DIRECCION'];
    expect((await read('CALLE ULZANA 23 1D')).pieceKey, isNull);
    final third = await read('CALLE ULZAMA 23 1D');
    expect(third.pieceKey, isNotNull);
    expect(third.draft.fields['DIRECCION'], good);
    // A misread that comes last never replaces the street the other frames agree on.
    final fourth = await read('CALLE UIZAMA 23 1D');
    expect(fourth.draft.fields['DIRECCION'], good);
  });

  test('each faint field is voted on its own: a different misread per frame still confirms on the third read', () async {
    var now = 0;
    var sample = const TemplateOcrRead('');
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '', recognizeTemplateText: (_) async => sample,
      closePort: () async {}, clearFrame: (_) {}, rotationOf: (_) => 0,
      onChanged: () {}, nowMilliseconds: () => now);
    addTearDown(session.dispose);
    Future<RealLabelProbeSnapshot> read(String street, String postal, {String suffix = '8212'}) async {
      now += 500;
      sample = TemplateOcrRead('PERSONA DE PRUEBA\n$street\n$postal', brandId: 'amazon', amazonModel01: true,
          amazonSuffix: suffix, recipientBlock: true, operatorTextOnly: true);
      await session.recognize(now);
      return session.latest!;
    }
    final first = await read('CALLE MAYOR 7 1D', '31610 VILLAVA');
    expect(first.accepted, isFalse);
    // Street noise in the second frame, postcode noise in the third: no frame
    // repeats the whole address, yet every field has a two-read majority.
    expect((await read('CALLE MAYQR 7 1D', '31610 VILLAVA')).pieceKey, isNull);
    final third = await read('CALLE MAYOR 7 1D', '31616 VILLAVA');
    expect(third.accepted, isTrue);
    expect(third.pieceKey, isNotNull);
    expect(third.draft.fields['CP'], '31610');
    expect(third.draft.fields['DIRECCION'], first.draft.fields['DIRECCION']);
    expect(third.amazonPieceSuffix, '8212');
    // Later noise never replaces the voted fields or the identity.
    final fourth = await read('CALLE MAYOR 7 1D', '31010 VILLAVA');
    expect(fourth.draft.fields['CP'], '31610');
    expect(fourth.pieceKey, third.pieceKey);
    // Different digits are another package with its own identity.
    now += 10000;
    expect((await read('CALLE MAYOR 7 1D', '31610 VILLAVA', suffix: '9957')).pieceKey, isNull);
    final other = await read('CALLE MAYOR 7 1D', '31610 VILLAVA', suffix: '9957');
    expect(other.pieceKey, isNotNull);
    expect(other.pieceKey, isNot(third.pieceKey));
  });

  test('field voting never settles a split and never picks house, floor or door digits', () {
    ({String street, String raw, String postal, String locality, int at}) r(String street, String postal) =>
        (street: street, raw: street, postal: postal, locality: 'VILLAVA', at: 0);
    expect(voteAmazonFields([r('CALLE MAYOR 7 1D', '31610')]).settled, isFalse);
    // One vote each: a tie is never resolved by order.
    expect(voteAmazonFields([r('CALLE MAYOR 7 1D', '31610'), r('CALLE MAYOR 7 1D', '31616')]).postal, isNull);
    // Three different floors: no central choice among digits.
    expect(voteAmazonFields([r('CALLE MAYOR 7 1D', '31610'), r('CALLE MAYOR 7 2D', '31610'),
        r('CALLE MAYOR 7 3D', '31610')]).street, isNull);
    // Three letter variants with the same digits: the central one wins.
    expect(voteAmazonFields([r('CALLE MAYQR 7 1D', '31610'), r('CALLE MAYOR 7 1D', '31610'),
        r('CALLE MAVOR 7 1D', '31610')]).street, 'CALLE MAYOR 7 1D');
    // An invalid postcode never votes.
    expect(voteAmazonFields([r('CALLE MAYOR 7 1D', '99999'), r('CALLE MAYOR 7 1D', '99999')]).postal, isNull);
  });

  test('workspace capture requires a repeated carrier matching the live selection', () async {
    String? selected = 'GLS';
    final attempts = <String>[];
    var successes = 0;
    final controller = CaptureAssignmentController(
      store: _UnusedCaptureStore(), loadId: 'LOAD', onChanged: () {},
      selectedOperator: () => selected,
      onSaved: (_, _) => successes++,
      beforeSave: (id) async {
        attempts.add(id);
        throw StateError('simulate a failed write to exercise retry');
      },
    );
    addTearDown(controller.dispose);
    final draft = RealLabelProbeParser.parse(
      'PERSONA DE PRUEBA\nCALLE MAYOR 12\n31610 VILLAVA', recipientBlock: true);
    RealLabelProbeSnapshot sample(String text, {bool repeated = true}) =>
        RealLabelProbeSnapshot(draft, true, 5, 300, operatorRepeated: repeated, pieceKey: 'P:PKG0001',
          operatorEvidence: OperatorEvidenceResolver.resolve(
            text: text, visualBrands: const [], templateBrands: const []));
    final gls = sample('GLS');
    expect(gls.accepted, isTrue);
    expect(gls.operatorEvidence.brand?.id, 'gls');
    for (final invalid in [sample(''), sample('DHL'), sample('GLS', repeated: false),
        sample('GLS DHL')]) {
      expect(controller.operatorIssue(invalid), isNotNull);
      await controller.observe(invalid);
      await controller.registerAnother(invalid);
    }
    selected = null;
    await controller.observe(gls);
    expect(attempts, isEmpty);
    expect(controller.count, 0);
    expect(successes, 0);
    selected = ' g.l.s. ';
    expect(controller.operatorIssue(gls), isNull);
    await controller.observe(gls);
    expect(attempts, hasLength(1));
    expect(controller.needsRetry, isTrue);
    selected = 'DHL';
    await controller.retry();
    expect(attempts, hasLength(1));
    expect(controller.error, CaptureAssignmentController.operatorMismatchMessage);
    expect(controller.count, 0);
    expect(successes, 0);
    selected = 'GLS';
    await controller.retry();
    expect(attempts, [attempts.first, attempts.first]);
  });

  test('two captures remain necessary and destination names cannot identify the operator', () async {
    var now = 0;
    var address = 'PERSONA GLS\nCALLE MAYOR 12\n31610 VILLAVA';
    var operatorText = '';
    final session = RealLabelProbeSession<LabelOcrFrame>(
      recognizeText: (_) async => throw StateError('General fallback forbidden'),
      recognizeTemplateText: (_) async => TemplateOcrRead(address,
          recipientBlock: true, operatorText: operatorText, operatorTextOnly: true),
      closePort: () async {}, clearFrame: (f) => f.clear(),
      rotationOf: (f) => f.rotation, onChanged: () {}, nowMilliseconds: () => now,
    );
    addTearDown(session.dispose);
    await session.recognize(frame());
    expect(session.latest!.confirmed, isFalse);
    now = 300;
    await session.recognize(frame());
    expect(session.latest!.confirmed, isTrue);
    expect(session.latest!.operatorEvidence.isKnown, isFalse);
    operatorText = 'GLS';
    now = 600;
    await session.recognize(frame());
    expect(session.latest!.operatorRepeated, isFalse);
    now = 900;
    await session.recognize(frame());
    expect(session.latest!.operatorRepeated, isTrue);
    expect(session.latest!.accepted, isTrue);
    address = 'OTRA PERSONA\nCALLE MAYOR 18\n31610 VILLAVA';
    now = 1200;
    await session.recognize(frame());
    expect(session.latest!.confirmed, isFalse);
    expect(session.latest!.draft.fields['DIRECCION'], 'CALLE MAYOR 18');
  });

  for (final size in [const Size(390, 850), const Size(320, 568), const Size(844, 390)]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('instruction sits below guide without intercepting touches $size scale=$scale', (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var taps = 0;
        final geometry = GuidedRecipientGeometry(size, 9 / 16, 90);
        await tester.pumpWidget(MaterialApp(builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!), home: Scaffold(body: Stack(fit: StackFit.expand, children: [
            GestureDetector(onTap: () => taps++, child: const ColoredBox(color: Colors.black)),
            GuidedRecipientOverlay(geometry: geometry),
          ]))));
        final instruction = tester.getRect(find.byKey(const Key('guided-recipient-instruction')));
        expect(instruction.top, greaterThan(geometry.frame.bottom));
        expect(instruction.right, lessThanOrEqualTo(size.width));
        expect(instruction.bottom, lessThanOrEqualTo(size.height));
        await tester.tapAt(geometry.frame.center);
        expect(taps, 1);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  test('GLS: the only standalone postcode of the label completes a recipient block without one', () {
    OcrTextObservation context(List<String> rows) => OcrTextObservation(text: rows.join('\n'), lines: [
      for (var i = 0; i < rows.length; i++)
        OcrTextLine(rows[i], left: 10, top: 10.0 + i * 20, right: 200, bottom: 25.0 + i * 20),
    ]);
    const block = 'PERSONA DE PRUEBA\nCalle Mayor, 7, 1d\nVillava\nNAVARRA';
    final text = glsRecipientWithPostcode(block, context(['GLS.', 'BusinessParcel (24)', 'T40', 'MUTILVA BAJA', '31610 1/1']));
    expect(text, 'PERSONA DE PRUEBA\nCalle Mayor, 7, 1d\n31610 Villava');
    final draft = RealLabelProbeParser.parse(text!, recipientBlock: true);
    expect(draft.fields['CP'], '31610');
    expect(draft.fields['LOCALIDAD'], 'Villava');
    expect(draft.fields['DIRECCION'], contains('Mayor'));
    // The routing block inside the frame: its postcode is used, its lines are not.
    expect(glsRecipientWithPostcode('$block\nMUTILVA BAJA\n31610 1/1', context(['GLS.'])),
        'PERSONA DE PRUEBA\nCalle Mayor, 7, 1d\n31610 Villava');
    // Two candidate postcodes, or a block that already has one: nothing is added.
    expect(glsRecipientWithPostcode(block, context(['31610 1/1', '28001'])), isNull);
    expect(glsRecipientWithPostcode('PERSONA\nCalle Mayor 7\n31600 Burlada', context(['31610 1/1'])), isNull);
    // A sender postcode inside an address line is never standalone.
    expect(glsRecipientWithPostcode(block, context(['Avd. Prueba 8', '28940 FONTANAR'])), isNull);
  });

  test('a carrier logo line framed with the recipient identifies the carrier; a brand word in a name never does', () {
    expect(carrierLogoLines(['GLS.']), {'gls'});
    expect(carrierLogoLines(['GLS. 43001340749371']), {'gls'});
    expect(carrierLogoLines(['PERSONA GLS', 'Calle GLS 5', 'GLS SERVICIOS SL']), isEmpty);
    OcrTextObservation context(List<String> rows) => OcrTextObservation(text: rows.join('\n'), lines: [
      for (var i = 0; i < rows.length; i++)
        OcrTextLine(rows[i], left: 10, top: 10.0 + i * 20, right: 200, bottom: 25.0 + i * 20),
    ]);
    expect(glsRecipientWithPostcode('GLS. 43001340749371\nPERSONA DE PRUEBA\nCalle Mayor, 7, 1d\nVillava\nNAVARRA\nMUTILVA BAJA\n31610 1/1',
        context(const [])), 'PERSONA DE PRUEBA\nCalle Mayor, 7, 1d\n31610 Villava');
  });
}
