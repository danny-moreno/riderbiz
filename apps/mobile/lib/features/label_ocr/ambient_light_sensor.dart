import 'dart:async';

import 'package:flutter/services.dart';

/// Ambient light in lux from the phone's light sensor, polled once a second
/// while the reader is open. Null when the phone has no sensor.
class AmbientLightSensor {
  static const _channel = MethodChannel('riderbiz/ambient-light');
  Timer? _poll;
  double? lux;

  Future<void> start() async {
    try {
      final available = await _channel.invokeMethod<bool>('start') ?? false;
      if (!available) return;
      _poll ??= Timer.periodic(const Duration(seconds: 1), (_) async {
        try {
          lux = await _channel.invokeMethod<double>('lux');
        } on PlatformException {
          lux = null;
        }
      });
    } on MissingPluginException {
      // Tests and platforms without the sensor: image brightness only.
    } on PlatformException {
      // Same.
    }
  }

  Future<void> stop() async {
    _poll?.cancel();
    _poll = null;
    lux = null;
    try {
      await _channel.invokeMethod<void>('stop');
    } on MissingPluginException {
      // Nothing to stop.
    } on PlatformException {
      // Same.
    }
  }
}
