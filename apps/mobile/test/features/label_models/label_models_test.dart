import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_models/label_model.dart';
import 'package:riderbiz_mobile/features/label_models/label_model_engine.dart';
import 'package:riderbiz_mobile/features/label_models/template_nv21_input.dart';
import 'package:riderbiz_mobile/features/operator_identification/visual_logo_detector.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';

const zones = {
  'recipient': LabelRegion(.1, .26, .7, .1),
  'street': LabelRegion(.1, .4, .8, .1),
  'destination': LabelRegion(.1, .56, .7, .1),
};
const bounds = LabelRegion(.125, 1 / 12, .75, 5 / 6);
LogoLumaImage paper({
  int width = 160,
  int height = 240,
  LabelRegion box = bounds,
  int variant = 0,
  int privateInk = 0,
  bool blank = false,
}) {
  final bytes = Uint8List(width * height)..fillRange(0, width * height, 20);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final px = (x + .5) / width, py = (y + .5) / height;
      if (!box.contains(px, py)) continue;
      final u = (px - box.x) / box.width, v = (py - box.y) / box.height;
      var ink =
          !blank &&
          ((variant == 0
                  ? v > .04 && v < .17 && u > .13 && u < .87
                  : v > .05 && v < .2 && u > .05 && u < .3) ||
              (v > .79 &&
                  v < .95 &&
                  u > .15 &&
                  u < .85 &&
                  (u * 24).floor().isEven));
      if (LabelRegion.union(zones.values).contains(u, v)) ink = privateInk == 1;
      bytes[y * width + x] = ink ? 15 : 230;
    }
  }
  return LogoLumaImage(bytes, width, height);
}

LearnedLabelModel model({
  String id = 'm1',
  String brand = 'amazon',
  int variant = 0,
}) {
  final image = paper(variant: variant);
  return LearnedLabelModel(
    id: id,
    name: 'Modelo de prueba',
    brandId: brand,
    aspect: .6,
    regions: zones,
    signature: LabelModelEngine.signature(
      image,
      bounds,
      LabelRegion.union(zones.values),
    ),
  );
}

void main() {
  test('locates complete label and identifies its static layout', () {
    final image = paper(), m = model();
    expect(LabelModelEngine.locate(image), hasLength(1));
    final hit = LabelModelEngine.match(image, [m]);
    expect(hit, isNotNull);
    expect(hit!.model.id, 'm1');
    expect(hit.score, 1);
  });
  test('changes in recipient/delivery area do not change stored design', () {
    final a = LabelModelEngine.signature(
      paper(privateInk: 0),
      bounds,
      LabelRegion.union(zones.values),
    );
    final b = LabelModelEngine.signature(
      paper(privateInk: 1),
      bounds,
      LabelRegion.union(zones.values),
    );
    expect(a, orderedEquals(b));
  });
  test('excluded tracking/reference zones vary without changing layout', () {
    const excluded = LabelRegion(.1, .76, .8, .22);
    final a = paper(), b = paper();
    for (var y = 0; y < b.height; y++) {
      for (var x = 0; x < b.width; x++) {
        final u = ((x + .5) / b.width - bounds.x) / bounds.width;
        final v = ((y + .5) / b.height - bounds.y) / bounds.height;
        if (excluded.contains(u, v)) b.bytes[y * b.width + x] = 230;
      }
    }
    final regionMap = {...zones, 'ignore_1': excluded};
    final m = LearnedLabelModel(
      id: 'tracking',
      name: 'DHL variant',
      brandId: 'dhl',
      aspect: .6,
      regions: regionMap,
      signature: LabelModelEngine.signature(
        a,
        bounds,
        LabelRegion.union(zones.values),
        ignored: [excluded],
      ),
    );
    expect(LabelModelEngine.match(b, [m])?.model.id, 'tracking');
    expect(m.delivery.bottom, lessThan(.75));
    final restored = LearnedLabelModel.fromJson(m.toJson());
    expect(restored.regions['ignore_1']!.y, .76);
    final bad = Uint8List.fromList(m.signature)..[21 * 16 + 8] = 255;
    expect(
      () => LearnedLabelModel(
        id: 'private',
        name: 'test',
        brandId: 'dhl',
        aspect: .6,
        regions: regionMap,
        signature: bad,
      ),
      throwsFormatException,
    );
  });
  test('static matching tolerates scale and translation in the frame', () {
    final image = paper(
      width: 320,
      height: 480,
      box: const LabelRegion(.2, .1, .6, 2 / 3),
    );
    expect(LabelModelEngine.match(image, [model()])?.model.id, 'm1');
  });
  test('different layouts are not forced to the saved operator', () {
    expect(LabelModelEngine.match(paper(variant: 1), [model()]), isNull);
  });
  test('blank, low contrast and cut-off paper are unknown', () {
    final flat = LogoLumaImage(
      Uint8List(160 * 240)..fillRange(0, 160 * 240, 200),
      160,
      240,
    );
    for (final image in [
      flat,
      paper(blank: true),
      paper(box: const LabelRegion(0, 0, .75, .9)),
    ]) {
      expect(LabelModelEngine.match(image, [model()]), isNull);
    }
  });
  test('indistinguishable competing models refuse a crop', () {
    expect(
      LabelModelEngine.match(paper(), [model(), model(id: 'm2', brand: 'dhl')]),
      isNull,
    );
  });
  test('model labels, bounds and signature round-trip with no photo', () {
    final m = model(),
        raw = m.toJson(),
        restored = LearnedLabelModel.fromJson(m.toJson());
    expect(restored.brandId, 'amazon');
    expect(restored.signature, orderedEquals(m.signature));
    expect(
      raw.keys,
      unorderedEquals([
        'schema',
        'id',
        'name',
        'brandId',
        'aspect',
        'regions',
        'signature',
      ]),
    );
    expect(jsonEncode(raw), isNot(contains('Persona')));
  });
  test('masked cells cannot persist data inside the delivery block', () {
    final m = model(), signature = Uint8List.fromList(m.signature);
    signature[12 * 16 + 8] = 255;
    expect(
      () => LearnedLabelModel(
        id: 'm',
        name: 'Test',
        brandId: 'amazon',
        aspect: .6,
        regions: zones,
        signature: signature,
      ),
      throwsFormatException,
    );
  });
  test('invalid model and catalog data are rejected', () {
    for (final change in [
      <String, dynamic>{'brandId': 'unknown'},
      <String, dynamic>{'aspect': double.infinity},
      <String, dynamic>{'signature': 'AA=='},
      <String, dynamic>{'schema': 2},
    ]) {
      expect(
        () => LearnedLabelModel.fromJson({...model().toJson(), ...change}),
        throwsFormatException,
      );
    }
    expect(
      () => LabelModelStore.validateList([model(), model()]),
      throwsFormatException,
    );
  });
  test(
    'models survive constructing a new store and deleting a model',
    () async {
      String? json;
      final a = LabelModelStore(
        read: () async => json,
        write: (v) async => json = v,
      );
      expect(await a.load(), isEmpty);
      await a.save([model()]);
      final b = LabelModelStore(
        read: () async => json,
        write: (v) async => json = v,
      );
      expect((await b.load()).single.brandId, 'amazon');
      await b.save([]);
      expect(await a.load(), isEmpty);
    },
  );
  test('failed storage write preserves the previous saved model', () async {
    String? json;
    final normal = LabelModelStore(
      read: () async => json,
      write: (v) async => json = v,
    );
    await normal.save([model()]);
    final before = json,
        failed = LabelModelStore(
          read: () async => json,
          write: (_) async => throw StateError('test'),
        );
    await expectLater(failed.save([]), throwsStateError);
    expect(json, before);
  });
  test('corrupt stored data is never reset silently', () async {
    var raw = 'invalid';
    final s = LabelModelStore(
      read: () async => raw,
      write: (v) async => raw = v,
    );
    await expectLater(s.load(), throwsFormatException);
    expect(raw, 'invalid');
  });
  test('only two separate stable observations activate a crop', () {
    final hit = LabelModelEngine.match(paper(), [model()])!,
        t = LabelModelTracker();
    expect(t.take(hit, 100), isNull);
    expect(t.take(hit, 100), isNull);
    expect(t.take(hit, 200), isNotNull);
    t.reset();
    expect(t.take(hit, 300), isNull);
    expect(t.take(hit, 3001), isNull);
  });
  test('tracker keeps a periodic general view and resets on unknown', () {
    final hit = LabelModelEngine.match(paper(), [model()])!,
        t = LabelModelTracker();
    expect(t.take(hit, 100), isNull);
    for (final ms in [200, 300, 400]) {
      expect(t.take(hit, ms), isNotNull);
    }
    expect(t.take(hit, 500), isNull);
    expect(t.take(null, 600), isNull);
    expect(t.take(hit, 700), isNull);
  });
  test('visual worker agrees and preserves the camera thumbnail', () async {
    final image = paper(), before = Uint8List.fromList(paper().bytes);
    expect(
      (await LabelModelEngine.matchOffThread(image, [model()]))?.model.id,
      'm1',
    );
    expect(image.bytes, orderedEquals(before));
  });
  for (final rotation in [0, 90, 180, 270]) {
    test(
      'NV21 region preserves chroma pairs and source ownership at $rotation degrees',
      () {
        const w = 16, h = 24;
        final bytes = Uint8List(w * h * 3 ~/ 2);
        for (var i = 0; i < w * h; i++) {
          bytes[i] = i % 200;
        }
        for (var i = w * h; i < bytes.length; i++) {
          bytes[i] = i.isEven ? 170 : 90;
        }
        final before = Uint8List.fromList(bytes),
            result = TemplateNv21Input.prepare(
              bytes,
              width: w,
              height: h,
              rotation: rotation,
              region: const LabelRegion(.25, .25, .5, .5),
            );
        expect(result.width.isEven, isTrue);
        expect(result.height.isEven, isTrue);
        expect(result.rotation, rotation);
        for (
          var i = result.width * result.height;
          i < result.bytes.length;
          i++
        ) {
          expect(result.bytes[i], i.isEven ? 170 : 90);
        }
        expect(bytes, orderedEquals(before));
        result.clear();
        expect(result.bytes.every((v) => v == 0), isTrue);
      },
    );
  }
  test(
    'NV21 worker does not wipe original frame and rejects invalid geometry',
    () async {
      final bytes = Uint8List(16 * 24 * 3 ~/ 2)
        ..fillRange(0, 16 * 24 * 3 ~/ 2, 100);
      final result = await TemplateNv21Input.prepareOffThread(
        bytes,
        width: 16,
        height: 24,
        rotation: 90,
        region: const LabelRegion(.25, .25, .5, .5),
        enhance: false,
      );
      expect(bytes.every((v) => v == 100), isTrue);
      expect(result.bytes.length, result.width * result.height * 3 ~/ 2);
      expect(
        () => TemplateNv21Input.prepare(
          bytes,
          width: 15,
          height: 24,
          rotation: 45,
          region: const LabelRegion(0, 0, 1, 1),
        ),
        throwsArgumentError,
      );
    },
  );
  test('design evidence is labelled as design, never as a detected logo', () {
    final e = OperatorEvidenceResolver.resolve(
      text: '',
      visualBrands: [],
      templateBrands: ['amazon'],
    );
    expect(e.source, OperatorEvidenceSource.template);
    expect(e.brand!.commerce, isTrue);
    final conflict = OperatorEvidenceResolver.resolve(
      text: 'DHL',
      visualBrands: [],
      templateBrands: ['gls'],
    );
    expect(conflict.conflict, isTrue);
    final compatible = OperatorEvidenceResolver.resolve(
      text: 'DHL',
      visualBrands: [],
      templateBrands: ['dhl'],
    );
    expect(compatible.source, OperatorEvidenceSource.combined);
  });
  test(
    'template OCR is one observation and still requires two frames',
    () async {
      var calls = 0;
      final s = RealLabelProbeSession<int>(
        recognizeText: (_) async {
          throw StateError('legacy should not run');
        },
        recognizeTemplateText: (_) async {
          calls++;
          return const TemplateOcrRead(
            'Calle Roble 4\n31610 Villava',
            modelName: 'Test',
            brandId: 'amazon',
          );
        },
        closePort: () async {},
        clearFrame: (_) {},
        rotationOf: (_) => 90,
        onChanged: () {},
        nowMilliseconds: () => calls * 300,
      );
      await s.recognize(1);
      expect(s.latest!.confirmed, isFalse);
      expect(s.latest!.layoutModelName, 'Test');
      await s.recognize(2);
      expect(s.latest!.confirmed, isTrue);
      expect(
        s.latest!.operatorEvidence.source,
        OperatorEvidenceSource.template,
      );
      s.dispose();
    },
  );
  test('conflicting design and logo block address confirmation', () async {
    var calls = 0;
    final s = RealLabelProbeSession<int>(
      recognizeText: (_) async => '',
      recognizeTemplateText: (_) async {
        calls++;
        return const TemplateOcrRead(
          'Calle Roble 4\n31610 Villava',
          modelName: 'Test',
          brandId: 'gls',
        );
      },
      detectLogos: (_) async => const VisualLogoScan(
        hits: [
          VisualLogoHit(
            brandId: 'dhl',
            templateId: 'test',
            score: 1,
            x: 0,
            y: 0,
            width: .5,
            height: .2,
          ),
        ],
      ),
      closePort: () async {},
      clearFrame: (_) {},
      rotationOf: (_) => 90,
      onChanged: () {},
      nowMilliseconds: () => calls * 300,
    );
    await s.recognize(1);
    await s.recognize(2);
    expect(s.latest!.operatorEvidence.conflict, isTrue);
    expect(s.latest!.draft.ambiguous, isTrue);
    expect(s.latest!.confirmed, isFalse);
    s.dispose();
  });
}
