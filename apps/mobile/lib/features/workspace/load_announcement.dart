import 'package:flutter/services.dart';

/// RB-RUTA-040 P2 (approved by Danny, 30/11/2026): where the package goes in
/// the van, said and shown the moment its label is saved.
///
/// The slot comes from the zone the rider drew in the vehicle editor (cab at
/// the top, rear doors at the bottom), so nothing is chosen per package. The
/// announcement carries only the stop ID and the slot: never the address,
/// the recipient or the package code (DEC-2026-008, DEC-2026-009).

/// «Delante izquierda», «Centro», «Detrás derecha»… from the zone rectangle.
/// Null when the zone has no drawing.
String? vehicleSlotFor(Iterable<Map<String, dynamic>> zones, String? zoneName) {
  final name = zoneName?.trim().toUpperCase() ?? '';
  if (name.isEmpty) return null;
  for (final zone in zones) {
    final label = '${zone['label'] ?? zone['name'] ?? ''}'.trim().toUpperCase();
    if (label != name) continue;
    final x = zone['x'], y = zone['y'], w = zone['w'], h = zone['h'];
    if (x is! num || y is! num || w is! num || h is! num) return null;
    final cx = x + w / 2, cy = y + h / 2;
    final depth = cy < 1 / 3 ? 'Delante' : cy < 2 / 3 ? 'Centro' : 'Detrás';
    final side = cx < .4 ? 'izquierda' : cx > .6 ? 'derecha' : '';
    return side.isEmpty ? depth : '$depth $side';
  }
  return null;
}

/// What the strip under the camera shows: «A1-07 · Delante izquierda», and
/// «A1-07·2 · …» from the second package of the same stop.
String placementLine(String code, String? slot, {int piece = 1}) {
  final id = piece > 1 ? '$code·$piece' : code;
  return slot == null ? id : '$id · $slot';
}

/// Spanish names of the letters, so the voice never guesses («A» read as
/// «af» on the Samsung, Danny 30/11/2026).
const _letterNames = {
  'A': 'á', 'B': 'be', 'C': 'ce', 'D': 'de', 'E': 'é', 'F': 'efe', 'G': 'ge',
  'H': 'hache', 'I': 'í', 'J': 'jota', 'K': 'ka', 'L': 'ele', 'M': 'eme',
  'N': 'ene', 'Ñ': 'eñe', 'O': 'ó', 'P': 'pe', 'Q': 'cu', 'R': 'erre',
  'S': 'ese', 'T': 'te', 'U': 'ú', 'V': 'uve', 'W': 'uve doble', 'X': 'equis',
  'Y': 'i griega', 'Z': 'zeta',
};

/// The zone label said piece by piece: «A-1» → «a, 1»; «B2» → «be, 2».
/// Other characters (dashes, dots) only separate.
String spokenZone(String zone) => RegExp(r'[A-Za-zÑñ]|\d+')
    .allMatches(zone)
    .map((m) {
      final t = m.group(0)!;
      return _letterNames[t.toUpperCase()] ?? '${int.tryParse(t) ?? t}';
    })
    .join(', ');

/// What the phone says: «Parada 7. Delante izquierda.», and «Parada 7.
/// Paquete 2. Delante izquierda.» from the second package of the stop.
///
/// The slot already tells where the zone is, so the zone letter is only said
/// when the zone has no drawing. A single vowel letter is not reliable for
/// the voice: «A» came out as «af» on the Samsung in two versions and merged
/// with «Zona» in another (Danny, 30/11 and 1/12/2026). Stressed vowels
/// («á») are used when the letter has to be said.
String spokenPlacement(String code, String? slot, {int piece = 1}) {
  final dash = code.lastIndexOf('-');
  final zone = dash < 0 ? '' : code.substring(0, dash);
  final number = int.tryParse(code.substring(dash + 1)) ?? code.substring(dash + 1);
  final said = spokenZone(zone);
  return [
    if (slot == null && said.isNotEmpty) 'Zona $said.',
    'Parada $number.',
    if (piece > 1) 'Paquete $piece.',
    if (slot != null) '$slot.',
  ].join(' ');
}

/// Android text to speech, on the phone: placement phrases and the
/// next-stop and arrival notices. A missing engine or voice is silent and
/// never blocks reading.
class RiderVoice {
  RiderVoice({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('riderbiz/voice');
  final MethodChannel _channel;

  /// Longest text spoken whole (RiderVoice.kt MAX_TEXT); a longer one is cut
  /// at its last sentence. Until 05-12-2026 it was 80 and the notices of the
  /// route were dropped.
  static const maxText = 400;

  /// Starts the engine before the first label so the first phrase is not late.
  Future<void> warmUp() async {
    try {
      await _channel.invokeMethod<void>('warmUp');
    } catch (_) {}
  }

  Future<void> say(String text) async {
    try {
      await _channel.invokeMethod<void>('speak', {'text': text});
    } catch (_) {}
  }

  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {}
  }
}
