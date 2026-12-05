import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/navigator_audio.dart';

// Danny, 05-12-2026: the arrival notice, 5 s after the navigator's «has llegado».
void main() {
  NavigatorAudioState s({bool active = false, int since = -1}) =>
      (available: true, active: active, sinceEndMs: since);
  const zero = Duration.zero;

  test('while the navigator talks, it waits', () {
    expect(NavigatorQuiet.wait(s(active: true), zero), const Duration(seconds: 1));
  });

  test('5 s after the navigator stops talking', () {
    expect(NavigatorQuiet.wait(s(since: 1000), zero), const Duration(seconds: 4));
    expect(NavigatorQuiet.wait(s(since: 5000), zero), zero);
    // «Has llegado» said before stopping, 12 s ago: now.
    expect(NavigatorQuiet.wait(s(since: 12000), zero), zero);
  });

  test('a silent navigator: 5 s with the van stopped', () {
    expect(NavigatorQuiet.wait(s(), const Duration(seconds: 2)), const Duration(seconds: 3));
    expect(NavigatorQuiet.wait(s(since: 90000), const Duration(seconds: 5)), zero);
  });

  test('never more than 30 s stopped', () {
    expect(NavigatorQuiet.wait(s(active: true), const Duration(seconds: 30)), zero);
  });
}
