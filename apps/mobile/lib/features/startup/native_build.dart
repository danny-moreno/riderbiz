import 'package:flutter/foundation.dart';

/// Review build identity. Device deployment also verifies the installed APK hash.
const nativeBuildRevision = 'RB-UI-018';
String? _lastStage;
void traceNativeStage(String stage) {
  if (_lastStage == stage) return;
  _lastStage = stage;
  debugPrint('RB_UI_STAGE build=$nativeBuildRevision stage=$stage');
}
