enum OcrLightMode { auto, on, off }

/// Once automatic light is enabled, it stays on for this camera session.
/// This avoids an on/off loop caused by its own illumination.
class OcrLightPolicy {
  int? _darkSince;
  int? _lastTime;
  int _darkFrames = 0;
  bool _latched = false;

  /// Lux under which the ambient light is too dim to read a faint label
  /// (Danny, 25/11/2026: dim light did not switch the torch on, because auto
  /// exposure brightens the image; a dark table under good light did).
  static const dimLux = 50.0;

  bool observe({required int luma70, required int nowMilliseconds, double? lux}) {
    if (_lastTime != null && nowMilliseconds < _lastTime!) {
      reset();
    }
    _lastTime = nowMilliseconds;
    if (_latched) {
      return true;
    }
    // With a light sensor the ambient light decides; the image brightness
    // is used only on phones without one.
    final dark = lux != null ? lux < dimLux : luma70 < 80;
    if (!dark) {
      _darkSince = null;
      _darkFrames = 0;
      return false;
    }
    _darkSince ??= nowMilliseconds;
    _darkFrames++;
    if (_darkFrames >= 2 && nowMilliseconds - _darkSince! >= 400) {
      _latched = true;
    }
    return _latched;
  }

  void reset() {
    _darkSince = null;
    _lastTime = null;
    _darkFrames = 0;
    _latched = false;
  }
}
