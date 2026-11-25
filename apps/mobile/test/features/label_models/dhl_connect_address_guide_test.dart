import 'dart:typed_data';

import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_models/dhl_connect_address_guide.dart';
import 'package:riderbiz_mobile/features/label_models/label_model.dart';
import 'package:riderbiz_mobile/features/operator_identification/visual_logo_detector.dart';

LogoLumaImage label({
  bool missing = false,
  bool frame = false,
  bool thin = false,
  bool second = false,
  int personal = 0,
}) {
  const w = 480, h = 480;
  final b = Uint8List(w * h)..fillRange(0, w * h, 240);
  void rect(int x, int y, int width, int height) {
    for (var yy = y; yy < y + height; yy++) {
      for (var xx = x; xx < x + width; xx++) {
        b[yy * w + xx] = 10;
      }
    }
  }

  void block(int left, int right) {
    const top = 50, bottom = 140, arm = 24;
    final t = thin ? 2 : 4;
    if (!missing) {
      rect(left, top, arm, t);
      rect(left, top, t, arm);
    }
    rect(right - arm + 1, top, arm, t);
    rect(right - t + 1, top, t, arm);
    rect(left, bottom + arm - t, arm, t);
    rect(left, bottom, t, arm);
    rect(right - arm + 1, bottom + arm - t, arm, t);
    rect(right - t + 1, bottom, t, arm);
    if (frame) {
      rect(left, top, right - left, t);
      rect(left, bottom + arm - t, right - left, t);
      rect(left, top, t, bottom + arm - top);
      rect(right - t + 1, top, t, bottom + arm - top);
    }
  }

  if (second) {
    block(15, 215);
    block(265, 465);
  } else {
    block(30, 450);
  }
  // Variable print, away from the guide marks. The low percentile remains ink.
  for (var x = 60; x < 420; x += 8) {
    rect(x, 330, 3, 100);
  }
  rect(90, 90, personal == 0 ? 100 : 210, 4);
  rect(90, 105, 130, 3);
  return LogoLumaImage(b, w, h);
}

VisualLogoHit hit(String brand) => VisualLogoHit(
  brandId: brand,
  templateId: brand,
  score: .95,
  x: .7,
  y: .01,
  width: .2,
  height: .04,
);
void main() {
  LogoLumaImage cameraScene({
    bool missing = false,
    bool frame = false,
    bool second = false,
    int paper = 180,
    int ink = 85,
    int background = 0,
  }) {
    final scene = label(missing: missing, frame: frame, second: second);
    // A dark environment sets the low histogram percentile. Camera-printed
    // ink remains grey rather than black, as in the supplied recording.
    for (var y = 0; y < scene.height; y++) {
      for (var x = 0; x < scene.width; x++) {
        final at = y * scene.width + x;
        scene.bytes[at] = y < 15 || y > 450
            ? background
            : scene.bytes[at] < 100
            ? ink
            : paper;
      }
    }
    return scene;
  }

  test(
    'camera grey ink on paper against a dark environment locates all corners',
    () {
      final region = DhlConnectAddressGuide.locate(
        cameraScene(),
        dhlVisible: true,
      );
      expect(region, isNotNull);
      expect(region!.contains(.5, .2), isTrue);
      expect(region.bottom, lessThan(.35));
    },
  );
  test('camera-like histogram changes keep the same recipient geometry', () {
    final a = DhlConnectAddressGuide.locate(cameraScene(), dhlVisible: true)!;
    for (final values in [(180, 75, 0), (210, 105, 24), (230, 110, 35)]) {
      final b = DhlConnectAddressGuide.locate(
        cameraScene(paper: values.$1, ink: values.$2, background: values.$3),
        dhlVisible: true,
      )!;
      expect(b.toJson(), a.toJson());
    }
  });
  test('adaptive segmentation cannot invent a missing camera corner', () {
    expect(
      DhlConnectAddressGuide.locate(
        cameraScene(missing: true),
        dhlVisible: true,
      ),
      isNull,
    );
  });
  test(
    'adaptive segmentation rejects a closed frame under camera contrast',
    () {
      expect(
        DhlConnectAddressGuide.locate(
          cameraScene(frame: true),
          dhlVisible: true,
        ),
        isNull,
      );
    },
  );
  test('two camera rectangles remain ambiguous with adaptive segmentation', () {
    expect(
      DhlConnectAddressGuide.locate(
        cameraScene(second: true),
        dhlVisible: true,
      ),
      isNull,
    );
  });
  test('ink indistinguishable from paper never produces a guessed window', () {
    expect(
      DhlConnectAddressGuide.locate(cameraScene(ink: 165), dhlVisible: true),
      isNull,
    );
  });
  test('a second grey window cannot be hidden by a darker segmentation', () {
    final image = cameraScene(second: true);
    for (var y = 15; y <= 450; y++) {
      for (var x = 0; x < image.width ~/ 2; x++) {
        final at = y * image.width + x;
        if (image.bytes[at] == 85) image.bytes[at] = 10;
      }
    }
    expect(DhlConnectAddressGuide.locate(image, dhlVisible: true), isNull);
  });
  test('segmentation attempts preserve the source luma bytes', () {
    final image = cameraScene();
    final before = Uint8List.fromList(image.bytes);
    DhlConnectAddressGuide.locate(image, dhlVisible: true);
    expect(image.bytes, before);
  });

  test('locates delivery inside four corners on a white background', () {
    final r = DhlConnectAddressGuide.locate(label(), dhlVisible: true)!;
    expect(r.contains(.5, .2), isTrue);
    expect(r.y, greaterThan(.1));
    expect(r.bottom, lessThan(.35));
  });
  test('variable recipient print does not move the address window', () {
    final a = DhlConnectAddressGuide.locate(label(), dhlVisible: true)!;
    final b = DhlConnectAddressGuide.locate(
      label(personal: 1),
      dhlVisible: true,
    )!;
    expect(a.toJson(), b.toJson());
  });
  test('thin registration arms are accepted', () {
    expect(
      DhlConnectAddressGuide.locate(label(thin: true), dhlVisible: true),
      isNotNull,
    );
  });
  test('no current DHL signal means no DHL guide', () {
    expect(DhlConnectAddressGuide.locate(label(), dhlVisible: false), isNull);
  });
  test('missing corner and closed rectangle never select a delivery block', () {
    expect(
      DhlConnectAddressGuide.locate(label(missing: true), dhlVisible: true),
      isNull,
    );
    expect(
      DhlConnectAddressGuide.locate(label(frame: true), dhlVisible: true),
      isNull,
    );
  });
  test('two possible blocks are ambiguous', () {
    expect(
      DhlConnectAddressGuide.locate(label(second: true), dhlVisible: true),
      isNull,
    );
  });
  test('logo eligibility rejects unknown, failed and conflicting scans', () {
    expect(
      DhlConnectAddressGuide.eligible(VisualLogoScan(hits: [hit('dhl')])),
      isTrue,
    );
    expect(
      DhlConnectAddressGuide.eligible(
        VisualLogoScan(hits: [hit('dhl'), hit('amazon')]),
      ),
      isTrue,
    );
    expect(
      DhlConnectAddressGuide.eligible(
        VisualLogoScan(hits: [hit('dhl'), hit('ctt_express')]),
      ),
      isFalse,
    );
    expect(
      DhlConnectAddressGuide.eligible(
        VisualLogoScan(hits: [hit('ctt_express')]),
      ),
      isFalse,
    );
    expect(
      DhlConnectAddressGuide.eligible(
        VisualLogoScan(performed: false, hits: [hit('dhl')]),
      ),
      isFalse,
    );
  });
  test(
    'requires fresh stable geometry and reserves periodic general views',
    () {
      final t = DhlConnectGuideTracker();
      const r = LabelRegion(.1, .15, .8, .1);
      expect(t.take(r, 100), isNull);
      expect(t.take(r, 100), isNull);
      for (final ms in [200, 300, 400]) {
        expect(t.take(r, ms), isNotNull);
      }
      expect(t.take(r, 500), isNull);
      expect(t.take(null, 600), isNull);
      expect(t.take(r, 700), isNull);
      expect(t.take(r, 4000), isNull);
      t.reset();
      expect(t.take(r, 4100), isNull);
    },
  );
  test('moving a package loses the previous guide vote', () {
    final t = DhlConnectGuideTracker();
    const r = LabelRegion(.1, .15, .8, .1),
        moved = LabelRegion(.15, .15, .75, .1);
    expect(t.take(r, 100), isNull);
    expect(t.take(moved, 200), isNull);
    expect(t.take(moved, 300), isNotNull);
  });
  test('worker preserves the original pixels', () async {
    final image = label(), copy = Uint8List.fromList(label().bytes);
    expect(
      await DhlConnectAddressGuide.locateOffThread(image, dhlVisible: true),
      isNotNull,
    );
    expect(image.bytes, orderedEquals(copy));
  });
  const delivery = 'Persona de prueba\nVillava D 01º-D\n31610 Villava\nSPAIN';
  test('guided block reads a street without inventing a street prefix', () {
    final draft = RealLabelProbeParser.parse(delivery, recipientBlock: true);
    expect(draft.fields['DIRECCION'], 'Villava D 01º-D');
    expect(draft.fields['DESTINATARIO_CANDIDATO'], 'Persona de prueba');
    expect(draft.fields['CP'], '31610');
    expect(draft.fields['LOCALIDAD'], 'Villava');
    expect(draft.fields['PAIS'], 'España');
    expect(draft.hasAddress, isTrue);
  });
  test('general OCR cannot use the line-order shortcut', () {
    final draft = RealLabelProbeParser.parse(delivery);
    expect(draft.fields['DIRECCION'], isNull);
    expect(draft.fields['PAIS'], isNull);
  });
  test('foreign example does not fabricate a Spanish postcode', () {
    final draft = RealLabelProbeParser.parse(
      'Demo Recipient\nExample Street 67\n1012 KD Amsterdam\nNETHERLANDS',
      recipientBlock: true,
    );
    expect(draft.fields['PAIS'], 'Países Bajos');
    expect(draft.fields['CP'], isNull);
    expect(draft.hasAddress, isFalse);
  });
  test(
    'session preserves the recipient-block context but still needs two frames',
    () async {
      var ms = 0;
      final session = RealLabelProbeSession<int>(
        recognizeText: (_) async => '',
        recognizeTemplateText: (_) async => const TemplateOcrRead(
          delivery,
          modelName: DhlConnectAddressGuide.name,
          brandId: 'dhl',
          recipientBlock: true,
        ),
        closePort: () async {},
        clearFrame: (_) {},
        rotationOf: (_) => 0,
        onChanged: () {},
        nowMilliseconds: () => ms,
      );
      await session.recognize(1);
      expect(session.latest!.confirmed, isFalse);
      ms = 500;
      await session.recognize(2);
      expect(session.latest!.confirmed, isTrue);
      expect(session.latest!.draft.fields['DIRECCION'], 'Villava D 01º-D');
      session.dispose();
    },
  );
  test('DHL text can authorize geometry even when the logo was missed', () {
    expect(
      DhlConnectAddressGuide.eligibleText(
        'CMR\nDHL PARCEL CONNECT\n31610 Villava',
        const VisualLogoScan(),
      ),
      isTrue,
    );
    expect(
      DhlConnectAddressGuide.eligibleText(
        'DHL PARCEL CONNECT',
        const VisualLogoScan(performed: false),
      ),
      isTrue,
    );
  });
  test('text recovery refuses another carrier or a conflicting logo', () {
    expect(
      DhlConnectAddressGuide.eligibleText(
        'CTT EXPRESS',
        const VisualLogoScan(),
      ),
      isFalse,
    );
    expect(
      DhlConnectAddressGuide.eligibleText(
        'DHL PARCEL CONNECT',
        VisualLogoScan(hits: [hit('ctt_express')]),
      ),
      isFalse,
    );
    expect(
      DhlConnectAddressGuide.eligibleText(
        'DHL\nCTT EXPRESS',
        const VisualLogoScan(),
      ),
      isFalse,
    );
    expect(
      DhlConnectAddressGuide.eligibleText(
        'Calle DHL 7',
        const VisualLogoScan(),
      ),
      isFalse,
    );
  });
  test('text recovery loses its vote when current DHL text disappears', () {
    final t = DhlConnectGuideTracker();
    const r = LabelRegion(.1, .15, .8, .1);
    LabelRegion? observation(String text, int ms) => t.take(
      DhlConnectAddressGuide.eligibleText(text, const VisualLogoScan())
          ? r
          : null,
      ms,
    );
    expect(observation('DHL', 100), isNull);
    expect(observation('CTT EXPRESS', 200), isNull);
    expect(observation('DHL', 300), isNull);
    expect(observation('DHL', 400), isNotNull);
  });
  test('focused OCR retains current text evidence without injecting it into the address', () async {
    var ms = 0;
    final session = RealLabelProbeSession<int>(
      recognizeText: (_) async => '',
      recognizeTemplateText: (_) async => const TemplateOcrRead(
        delivery,
        modelName: DhlConnectAddressGuide.name,
        brandId: 'dhl',
        recipientBlock: true,
        operatorText: 'DHL',
      ),
      closePort: () async {},
      clearFrame: (_) {},
      rotationOf: (_) => 0,
      onChanged: () {},
      nowMilliseconds: () => ms,
    );
    await session.recognize(1);
    expect(session.latest!.confirmed, isFalse);
    expect(
      session.latest!.operatorEvidence.source,
      OperatorEvidenceSource.combined,
    );
    expect(session.latest!.draft.rawText, delivery);
    expect(
      session.latest!.draft.fields['DESTINATARIO_CANDIDATO'],
      'Persona de prueba',
    );
    ms = 500;
    await session.recognize(2);
    // This real label was printed without its street: confirmed, but held
    // for the rider to correct before it can be saved or routed.
    expect(session.latest!.confirmed, isTrue);
    expect(session.latest!.invalidStreet, isTrue);
    expect(session.latest!.accepted, isFalse);
    expect(session.latest!.operatorRepeated, isTrue);
    session.dispose();
  });
}
