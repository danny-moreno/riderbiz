import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';

void main() {
  for (final pair in [
    ['Amazon', 'amazon'],
    ['DHL PARCEL CONNECT', 'dhl'],
    ['ctt\nExpress', 'ctt_express'],
    ['GLS', 'gls'],
    ['Correos Express', 'correos_express'],
    ['Correos', 'correos'],
    ['SEUR', 'seur'],
    ['MRW', 'mrw'],
    ['UPS', 'ups'],
    ['DPD', 'seur'], // only last-mile operators: DPD delivers in Spain with SEUR
    ['FedEx', 'fedex'],
    ['InPost', 'inpost'],
  ]) {
    test('text route: ${pair[0]}', () {
      final e = OperatorEvidenceResolver.resolve(
        text: pair[0],
        visualBrands: [],
      );
      expect(e.brand!.id, pair[1]);
      expect(e.source, OperatorEvidenceSource.text);
    });
  }
  test(
    'logo alone identifies visible Amazon brand, not last-mile operator',
    () {
      final e = OperatorEvidenceResolver.resolve(
        text: '',
        visualBrands: ['amazon'],
      );
      expect(e.brand!.id, 'amazon');
      expect(e.brand!.commerce, isTrue);
      expect(e.source, OperatorEvidenceSource.logo);
    },
  );
  test('compatible modalities count as one piece of frame evidence', () {
    final e = OperatorEvidenceResolver.resolve(
      text: 'DHL',
      visualBrands: ['dhl'],
    );
    expect(e.source, OperatorEvidenceSource.both);
    final c = OperatorEvidenceConsensus();
    expect(c.observe(e, frameId: 1, nowMilliseconds: 0), isFalse);
    expect(c.observe(e, frameId: 1, nowMilliseconds: 100), isFalse);
    expect(c.observe(e, frameId: 2, nowMilliseconds: 300), isTrue);
  });
  test('text and logo of different carrier networks require review', () {
    final e = OperatorEvidenceResolver.resolve(
      text: 'GLS',
      visualBrands: ['dhl'],
    );
    expect(e.conflict, isTrue);
    expect(e.brand, isNull);
  });
  test('retailer and carrier coexist without replacing the carrier', () {
    final e = OperatorEvidenceResolver.resolve(
      text: 'DHL',
      visualBrands: ['amazon'],
    );
    expect(e.brand!.id, 'dhl');
    expect(e.commerceBrand!.id, 'amazon');
    expect(e.conflict, isFalse);
  });
  test('multiple visual carrier logos are ambiguous', () {
    final e = OperatorEvidenceResolver.resolve(
      text: '',
      visualBrands: ['dhl', 'ctt_express'],
    );
    expect(e.conflict, isTrue);
    expect(e.brand, isNull);
  });
  test(
    'streets, URLs, email and generic CTT never become carrier identities',
    () {
      for (final line in [
        'Calle Amazon 7',
        'C/ DHL 8',
        'Av. GLS 4',
        'https://dhl.com',
        'help@ups.example',
        'CTT',
        'UPSTAIRS',
        'UNKNOWN',
      ]) {
        expect(
          OperatorEvidenceResolver.resolve(
            text: line,
            visualBrands: [],
          ).isKnown,
          isFalse,
          reason: line,
        );
      }
    },
  );
  test(
    'unknown visual IDs and duplicate variants cannot create new brands',
    () {
      expect(
        OperatorEvidenceResolver.resolve(
          text: '',
          visualBrands: ['unregistered'],
        ).isKnown,
        isFalse,
      );
      final e = OperatorEvidenceResolver.resolve(
        text: '',
        visualBrands: ['dhl', 'dhl'],
      );
      expect(e.brand!.id, 'dhl');
      expect(e.conflict, isFalse);
    },
  );
  test(
    'candidate changes, stale frames, misses and conflicts reset repetition',
    () {
      final c = OperatorEvidenceConsensus();
      final d = OperatorEvidenceResolver.resolve(text: 'DHL', visualBrands: []);
      final g = OperatorEvidenceResolver.resolve(text: 'GLS', visualBrands: []);
      expect(c.observe(d, frameId: 1, nowMilliseconds: 100), isFalse);
      expect(c.observe(d, frameId: 2, nowMilliseconds: 400), isTrue);
      expect(c.observe(g, frameId: 3, nowMilliseconds: 700), isFalse);
      expect(c.observe(g, frameId: 4, nowMilliseconds: 3800), isFalse);
      expect(
        c.observe(const OperatorEvidence(), frameId: 5, nowMilliseconds: 4000),
        isFalse,
      );
      expect(c.observe(d, frameId: 6, nowMilliseconds: 4300), isFalse);
      expect(c.observe(d, frameId: 7, nowMilliseconds: 4200), isFalse);
      c.reset();
      expect(c.confirmed, isFalse);
      // A frame with no carrier in view does not restart the count.
      expect(c.observe(d, frameId: 8, nowMilliseconds: 5000), isFalse);
      expect(c.observe(const OperatorEvidence(), frameId: 9, nowMilliseconds: 5500), isFalse);
      expect(c.observe(d, frameId: 10, nowMilliseconds: 6000), isTrue);
    },
  );
  test('a changed brand on a reused frame cannot inherit confirmation', () {
    final c = OperatorEvidenceConsensus();
    final d = OperatorEvidenceResolver.resolve(text: 'DHL', visualBrands: []);
    final g = OperatorEvidenceResolver.resolve(text: 'GLS', visualBrands: []);
    c.observe(d, frameId: 1, nowMilliseconds: 100);
    expect(c.observe(d, frameId: 2, nowMilliseconds: 300), isTrue);
    expect(c.observe(g, frameId: 2, nowMilliseconds: 400), isFalse);
    expect(c.observe(g, frameId: 3, nowMilliseconds: 600), isFalse);
  });
}
