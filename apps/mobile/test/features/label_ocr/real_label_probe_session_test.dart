import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';

const text =
    'Persona Ejemplo\nCalle Roble 4\nVilla Ejemplo Navarra\n31001\nLIQUID';

class ProbeFrame {
  ProbeFrame({this.unreadable = false});
  final bool unreadable;
  bool cleared = false;
}

void main() {
  test(
    'two independent reads expose candidates and private text only in memory',
    () async {
      var now = 100;
      final diagnostics = <String>[];
      final frames = [ProbeFrame(), ProbeFrame()];
      final s = RealLabelProbeSession<ProbeFrame>(
        recognizeText: (_) async => text,
        closePort: () async {},
        clearFrame: (f) => f.cleared = true,
        rotationOf: (_) => 90,
        onChanged: () {},
        onDiagnostic: diagnostics.add,
        nowMilliseconds: () => now,
      );
      await s.recognize(frames[0]);
      expect(s.latest!.confirmed, isFalse);
      now = 450;
      await s.recognize(frames[1]);
      expect(s.latest!.confirmed, isTrue);
      expect(s.latest!.confirmationMilliseconds, 350);
      expect(s.latest!.draft.rawText, text);
      expect(frames.every((f) => f.cleared), isTrue);
      expect(diagnostics.join(), isNot(contains('Roble')));
      expect(diagnostics.join(), isNot(contains('31001')));
      expect(diagnostics.join(), isNot(contains('Persona Ejemplo')));
      s.clear();
      expect(s.latest, isNull);
      s.dispose();
    },
  );

  test('busy frame is discarded and never votes', () async {
    final pending = Completer<String>();
    var calls = 0;
    final s = RealLabelProbeSession<ProbeFrame>(
      recognizeText: (_) {
        calls++;
        return pending.future;
      },
      closePort: () async {},
      clearFrame: (f) => f.cleared = true,
      rotationOf: (_) => 90,
      onChanged: () {},
    );
    final first = ProbeFrame(), second = ProbeFrame();
    final work = s.recognize(first);
    await s.recognize(second);
    expect(second.cleared, isTrue);
    expect(calls, 1);
    pending.complete(text);
    await work;
    expect(s.latest!.confirmed, isFalse);
    s.dispose();
  });

  test('clear during OCR invalidates late result', () async {
    final pending = Completer<String>();
    final s = RealLabelProbeSession<ProbeFrame>(
      recognizeText: (_) => pending.future,
      closePort: () async {},
      clearFrame: (f) => f.cleared = true,
      rotationOf: (_) => 90,
      onChanged: () {},
    );
    final frame = ProbeFrame();
    final work = s.recognize(frame);
    s.clear();
    pending.complete(text);
    await work;
    expect(s.latest, isNull);
    expect(frame.cleared, isTrue);
    s.dispose();
  });

  test('native error contents are never logged or displayed', () async {
    final logs = <String>[];
    final s = RealLabelProbeSession<ProbeFrame>(
      recognizeText: (_) async => throw StateError('PRIVATE ADDRESS 31001'),
      closePort: () async {},
      clearFrame: (f) => f.cleared = true,
      rotationOf: (_) => 90,
      onChanged: () {},
      onDiagnostic: logs.add,
    );
    await s.recognize(ProbeFrame());
    expect(s.latest, isNull);
    expect(s.error, isNot(contains('PRIVATE')));
    expect(logs, ['REAL_OCR_PROBE status=read_error']);
    expect(s.isBusy, isFalse);
    s.dispose();
  });

  test('dispose waits for pending recognition before closing port', () async {
    final pending = Completer<String>();
    var closed = false, notifications = 0;
    final s = RealLabelProbeSession<ProbeFrame>(
      recognizeText: (_) => pending.future,
      closePort: () async {
        closed = true;
      },
      clearFrame: (f) => f.cleared = true,
      rotationOf: (_) => 90,
      onChanged: () => notifications++,
    );
    final frame = ProbeFrame();
    final work = s.recognize(frame);
    s.dispose();
    expect(closed, isFalse);
    pending.complete(text);
    await work;
    await Future<void>.delayed(Duration.zero);
    expect(closed, isTrue);
    expect(s.latest, isNull);
    expect(notifications, 0);
    final discarded = ProbeFrame();
    await s.recognize(discarded);
    expect(discarded.cleared, isTrue);
  });

  group('unreadable frames and timing', () {
    RealLabelProbeSession<ProbeFrame> build(
      int Function() clock, {
      Future<TemplateOcrRead> Function(ProbeFrame)? template,
    }) => RealLabelProbeSession<ProbeFrame>(
      recognizeText: (frame) async {
        if (frame.unreadable) throw StateError('no read');
        return text;
      },
      recognizeTemplateText: template,
      closePort: () async {},
      clearFrame: (frame) => frame.cleared = true,
      rotationOf: (_) => 90,
      onChanged: () {},
      nowMilliseconds: clock,
    );

    test('an unreadable frame between two matching reads keeps the votes', () async {
      var now = 100;
      final s = build(() => now);
      await s.recognize(ProbeFrame());
      expect(s.latest!.confirmed, isFalse);
      now = 300;
      await s.recognize(ProbeFrame(unreadable: true));
      expect(s.latest, isNull);
      expect(s.error, isNotNull);
      now = 450;
      await s.recognize(ProbeFrame());
      expect(s.latest!.confirmed, isTrue);
      expect(s.latest!.confirmationMilliseconds, 350);
      expect(s.error, isNull);
      s.dispose();
    });

    test('votes kept across an unreadable frame still expire by time', () async {
      var now = 100;
      final s = build(() => now);
      await s.recognize(ProbeFrame());
      now = 3000;
      await s.recognize(ProbeFrame(unreadable: true));
      now = 3300;
      await s.recognize(ProbeFrame());
      expect(s.latest!.confirmed, isFalse);
      s.dispose();
    });

    test('the timing clock does not restart when the printed piece appears', () async {
      var now = 100;
      var withPiece = false;
      final s = build(
        () => now,
        template: (_) async => TemplateOcrRead(
          text,
          brandId: 'dhl',
          pieceKey: withPiece ? 'P:ABC123' : null,
        ),
      );
      await s.recognize(ProbeFrame());
      expect(s.latest!.firstMatchingFrameAt, 100);
      now = 450;
      withPiece = true;
      await s.recognize(ProbeFrame());
      expect(s.latest!.firstMatchingFrameAt, 100);
      s.dispose();
    });
  });
}
