enum OcrLightMode { auto, on, off }

/// Automatic torch.
/// - With a light sensor (Danny, 27/11/2026, measured on the Samsung): the
///   torch turns on between 0 and 6 lux (dimmer at 10 %) and turns off when the
///   light stays above 8 lux for 1 s (dimmer at 30 % gave 9-12 lux).
///   The first 1,5 s after opening are ignored (the sensor starts at 0).
/// - Without a sensor: dark image for 400 ms turns it on and it stays on for
///   the camera session (its own light would otherwise switch it off).
class OcrLightPolicy {
  static const onLux = 6.0;
  static const offLux = 8.0;
  static const _settleMs = 1500;
  static const _offMs = 1000;

  int? _startedAt;
  int? _darkSince;
  int? _brightSince;
  int? _lastTime;
  int _darkFrames = 0;
  bool _on = false;

  bool observe({required int luma70, required int nowMilliseconds, double? lux}) {
    if (_lastTime != null && nowMilliseconds < _lastTime!) {
      reset();
    }
    _lastTime = nowMilliseconds;
    _startedAt ??= nowMilliseconds;
    if (lux != null) {
      if (nowMilliseconds - _startedAt! < _settleMs) return _on;
      if (_on) {
        if (lux > offLux) {
          _brightSince ??= nowMilliseconds;
          if (nowMilliseconds - _brightSince! >= _offMs) {
            _on = false;
            _brightSince = null;
          }
        } else {
          _brightSince = null;
        }
        return _on;
      }
      if (lux <= onLux) {
        _darkSince ??= nowMilliseconds;
        _darkFrames++;
        if (_darkFrames >= 2 && nowMilliseconds - _darkSince! >= 400) _on = true;
      } else {
        _darkSince = null;
        _darkFrames = 0;
      }
      return _on;
    }
    if (_on) return true;
    if (luma70 >= 80) {
      _darkSince = null;
      _darkFrames = 0;
      return false;
    }
    _darkSince ??= nowMilliseconds;
    _darkFrames++;
    if (_darkFrames >= 2 && nowMilliseconds - _darkSince! >= 400) _on = true;
    return _on;
  }

  void reset() {
    _startedAt = null;
    _darkSince = null;
    _brightSince = null;
    _lastTime = null;
    _darkFrames = 0;
    _on = false;
  }
}
