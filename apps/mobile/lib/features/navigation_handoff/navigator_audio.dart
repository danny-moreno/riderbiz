import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// Danny, 05-12-2026: the second notice (the arrival voice and card) comes
/// 5 s after the navigator says «has llegado».
///
/// RiderBiz cannot know what Maps or Waze say. Android tells, with no
/// permission, whether a navigation guidance is playing and RiderBiz reads
/// only that: never what is said nor which app. Nothing is stored.
typedef NavigatorAudioState = ({bool available, bool active, int sinceEndMs});

abstract interface class NavigatorAudio {
  Future<NavigatorAudioState> state();
}

class PlatformNavigatorAudio implements NavigatorAudio {
  static const _channel = MethodChannel('riderbiz/navigator-audio');
  static const _none = (available: false, active: false, sinceEndMs: -1);

  @override
  Future<NavigatorAudioState> state() async {
    if (!Platform.isAndroid) return _none;
    try {
      final m = await _channel.invokeMapMethod<String, Object?>('state');
      if (m == null) return _none;
      return (
        available: m['available'] == true,
        active: m['active'] == true,
        sinceEndMs: (m['sinceEndMs'] as num?)?.toInt() ?? -1,
      );
    } on Object {
      return _none;
    }
  }
}

/// When the arrival notice may come. Pure, to test it.
abstract final class NavigatorQuiet {
  /// After the navigator's last words.
  static const after = Duration(seconds: 5);

  /// A voice that ended longer ago was not about this arrival.
  static const recent = Duration(seconds: 60);

  /// Never longer than this with the van stopped.
  static const maxWait = Duration(seconds: 30);

  /// How long to wait still; [Duration.zero]: now.
  static Duration wait(NavigatorAudioState s, Duration stoppedFor) {
    if (stoppedFor >= maxWait) return Duration.zero;
    if (s.active) return const Duration(seconds: 1);
    final since = Duration(milliseconds: s.sinceEndMs);
    if (s.sinceEndMs >= 0 && since < after) return after - since;
    if (s.sinceEndMs < 0 || since > recent) {
      // A silent navigator: 5 s with the van stopped.
      return stoppedFor >= after ? Duration.zero : after - stoppedFor;
    }
    return Duration.zero;
  }
}
