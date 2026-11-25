import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_models/dhl_connect_zone_reader.dart';
import 'package:riderbiz_mobile/features/label_models/dhl_connect_address_guide.dart';
import 'package:riderbiz_mobile/features/label_models/label_model.dart';
import 'package:riderbiz_mobile/features/label_ocr/ocr_text_observation.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';
import 'package:riderbiz_mobile/features/operator_identification/visual_logo_detector.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';

const region = LabelRegion(.11, .16, .77, .1);
const address = 'Persona de Prueba\nVillava D 01°-D\n31610 Villava\nSPAIN';
OcrTextObservation observation(String text) =>
    OcrTextObservation(text: text, lines: []);
VisualLogoScan scan([String? brand]) => VisualLogoScan(
  performed: true,
  hits: [
    if (brand != null)
      VisualLogoHit(
        brandId: brand,
        templateId: brand,
        score: .95,
        x: .7,
        y: .01,
        width: .2,
        height: .04,
      ),
  ],
);

void main() {
  test('current DHL logo reads only recipient interior, never full label or header', () async {
    final calls = <LabelRegion>[];
    final result = await DhlConnectZoneReader.read(
      geometry: region,
      stableRecipient: region,
      visual: scan('dhl'),
      recognizeRegion: (r) async {
        calls.add(r);
        return observation(address);
      },
    );
    expect(calls, [region]);
    expect(result.address!.text, address);
    expect(result.authorized, isTrue);
  });
  test(
    'text-only identification reads header then recipient as separate zones',
    () async {
      final calls = <LabelRegion>[];
      final result = await DhlConnectZoneReader.read(
        geometry: region,
        stableRecipient: region,
        visual: scan(),
        recognizeRegion: (r) async {
          calls.add(r);
          return observation(
            calls.length == 1 ? 'DHL PARCEL CONNECT' : address,
          );
        },
      );
      expect(calls.length, 2);
      expect(calls.first.bottom, lessThan(region.y));
      expect(calls.last, region);
      expect(result.operatorText, 'DHL');
      expect(result.address!.text, address);
    },
  );
  test(
    'unknown or conflicting header cannot authorize recipient OCR',
    () async {
      for (final entry in [('CTT EXPRESS', scan()), ('DHL', scan('gls'))]) {
        var calls = 0;
        final result = await DhlConnectZoneReader.read(
          geometry: region,
          stableRecipient: region,
          visual: entry.$2,
          recognizeRegion: (_) async {
            calls++;
            return observation(entry.$1);
          },
        );
        expect(calls, 1);
        expect(result.authorized, isFalse);
        expect(result.address, isNull);
      }
    },
  );
  test('missing corners never fall back to full-frame OCR', () async {
    var calls = 0;
    final result = await DhlConnectZoneReader.read(
      geometry: null,
      stableRecipient: null,
      visual: scan('dhl'),
      recognizeRegion: (_) async {
        calls++;
        return observation(address);
      },
    );
    expect(calls, 0);
    expect(result.address, isNull);
  });
  test('first unstable geometry waits without an address read', () async {
    var calls = 0;
    final result = await DhlConnectZoneReader.read(
      geometry: region,
      stableRecipient: null,
      visual: scan('dhl'),
      recognizeRegion: (_) async {
        calls++;
        return observation(address);
      },
    );
    expect(calls, 0);
    expect(result.authorized, isTrue);
    expect(result.address, isNull);
  });
  test('header is bounded above the recipient for both supplied layouts', () {
    for (final r in [region, const LabelRegion(.04, .10625, .847, .146)]) {
      final header = DhlConnectZoneReader.headerRegion(r)!;
      expect(header.valid, isTrue);
      expect(header.bottom, lessThan(r.y));
      expect(header.height, lessThan(.1));
      expect(header.x, greaterThanOrEqualTo(0));
      expect(header.right, lessThanOrEqualTo(1));
    }
  });
  test('zone stability mode never requests a periodic full-sheet view', () {
    final tracker = DhlConnectGuideTracker();
    expect(tracker.take(region, 0, periodicGeneral: false), isNull);
    for (var i = 1; i <= 20; i++) {
      expect(tracker.take(region, i * 100, periodicGeneral: false), region);
    }
    expect(tracker.take(null, 2200, periodicGeneral: false), isNull);
    expect(tracker.take(region, 2300, periodicGeneral: false), isNull);
  });
  test(
    'two fresh recipient crops confirm without sender metadata or barcodes',
    () async {
      var now = 0;
      final session = RealLabelProbeSession<int>(
        recognizeText: (_) async => '',
        recognizeTemplateText: (_) async {
          final read = await DhlConnectZoneReader.read(
            geometry: region,
            stableRecipient: region,
            visual: scan('dhl'),
            recognizeRegion: (_) async => observation(address),
          );
          return TemplateOcrRead(
            read.address!.text,
            recipientBlock: true,
            brandId: 'dhl',
            modelName: DhlConnectAddressGuide.name,
          );
        },
        closePort: () async {},
        clearFrame: (_) {},
        rotationOf: (_) => 90,
        onChanged: () {},
        nowMilliseconds: () => now,
        postalCatalog: riderbizNavarraPostalCatalog,
        countryCode: 'ES',
      );
      await session.recognize(1);
      expect(session.latest!.accepted, isFalse);
      now = 800;
      await session.recognize(2);
      // This real label was printed without its street: confirmed, but held
      // for the rider to correct before it can be saved or routed.
      expect(session.latest!.confirmed, isTrue);
      expect(session.latest!.invalidStreet, isTrue);
      expect(session.latest!.accepted, isFalse);
      expect(
        session.latest!.draft.fields['DESTINATARIO_CANDIDATO'],
        'Persona de Prueba',
      );
      expect(session.latest!.draft.fields['DIRECCION'], 'Villava D 01°-D');
      expect(session.latest!.draft.rawText, address);
      session.dispose();
    },
  );
}
