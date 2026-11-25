import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';
import 'package:riderbiz_mobile/features/operator_identification/visual_logo_detector.dart';

const amazon = VisualLogoScan(
  hits: [
    VisualLogoHit(
      brandId: 'amazon',
      templateId: 'amazon_smile',
      score: .95,
      x: .1,
      y: .1,
      width: .5,
      height: .1,
    ),
  ],
);

class Frame {
  bool cleared = false;
}

RealLabelProbeSession<Frame> session({
  required Future<String> Function(Frame) text,
  required Future<VisualLogoScan> Function(Frame) logo,
  void Function(String)? diagnostic,
  Future<void> Function()? close,
}) => RealLabelProbeSession<Frame>(
  recognizeText: text,
  detectLogos: logo,
  closePort: close ?? () async {},
  clearFrame: (f) => f.cleared = true,
  rotationOf: (_) => 90,
  onChanged: () {},
  onDiagnostic: diagnostic,
);

void main() {
  for (final mode in ['empty', 'error', 'oversized', 'too_many_lines']) {
    test('logo remains independent when OCR is $mode', () async {
      final s = session(
        text: (_) async => switch (mode) {
          'error' => throw StateError('PRIVATE OCR ERROR'),
          'oversized' => List.filled(16001, 'X').join(),
          'too_many_lines' => List.filled(161, 'X').join('\n'),
          _ => '',
        },
        logo: (_) async => amazon,
      );
      await s.recognize(Frame());
      expect(s.latest!.operatorEvidence.brand!.id, 'amazon');
      expect(s.latest!.operatorRepeated, isFalse);
      expect(s.latest!.confirmed, isFalse);
      expect(s.latest!.draft.rawText, '');
      await s.recognize(Frame());
      expect(s.latest!.operatorRepeated, isTrue);
      s.clear();
      await s.recognize(Frame());
      expect(s.latest!.operatorRepeated, isFalse);
      s.dispose();
    });
  }

  test('text alone survives visual failure', () async {
    final s = session(
      text: (_) async => 'GLS',
      logo: (_) async => throw StateError('visual unavailable'),
    );
    await s.recognize(Frame());
    expect(s.latest!.operatorEvidence.brand!.id, 'gls');
    expect(s.latest!.operatorEvidence.source!.name, 'text');
    s.dispose();
  });

  test('conflicting carrier signals remain unresolved', () async {
    final s = session(
      text: (_) async => 'GLS',
      logo: (_) async => const VisualLogoScan(
        hits: [
          VisualLogoHit(
            brandId: 'dhl',
            templateId: 'dhl',
            score: .95,
            x: .1,
            y: .1,
            width: .5,
            height: .1,
          ),
        ],
      ),
    );
    await s.recognize(Frame());
    await s.recognize(Frame());
    expect(s.latest!.operatorEvidence.conflict, isTrue);
    expect(s.latest!.operatorEvidence.brand, isNull);
    expect(s.latest!.operatorRepeated, isFalse);
    s.dispose();
  });

  test(
    'both readers finish before frame is cleared and port is closed',
    () async {
      final pendingText = Completer<String>(),
          pendingLogo = Completer<VisualLogoScan>();
      var closed = false;
      final s = session(
        text: (_) => pendingText.future,
        logo: (_) => pendingLogo.future,
        close: () async {
          closed = true;
        },
      );
      final f = Frame(), discarded = Frame();
      final work = s.recognize(f);
      await s.recognize(discarded);
      expect(discarded.cleared, isTrue);
      pendingText.complete('Amazon');
      await Future<void>.delayed(Duration.zero);
      expect(f.cleared, isFalse);
      s.dispose();
      expect(closed, isFalse);
      pendingLogo.complete(amazon);
      await work;
      await Future<void>.delayed(Duration.zero);
      expect(closed, isTrue);
      expect(f.cleared, isTrue);
      expect(s.latest, isNull);
    },
  );

  test('clear cancels pending fused result without a late vote', () async {
    final pending = Completer<VisualLogoScan>();
    final s = session(text: (_) async => 'Amazon', logo: (_) => pending.future);
    final work = s.recognize(Frame());
    s.clear();
    pending.complete(amazon);
    await work;
    expect(s.latest, isNull);
    await s.recognize(Frame());
    expect(s.latest!.operatorRepeated, isFalse);
    s.dispose();
  });

  test(
    'diagnostics include metadata but exclude address and raw OCR',
    () async {
      final logs = <String>[];
      final s = session(
        text: (_) async => 'Amazon\nPersona Ejemplo\nCalle Roble 4\n31001',
        logo: (_) async => amazon,
        diagnostic: logs.add,
      );
      await s.recognize(Frame());
      expect(logs.join(), contains('brand=amazon source=both'));
      for (final secret in ['Persona', 'Roble', '31001']) {
        expect(logs.join(), isNot(contains(secret)));
      }
      s.dispose();
    },
  );
}
