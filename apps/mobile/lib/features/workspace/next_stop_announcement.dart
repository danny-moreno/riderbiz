import 'dart:math' as math;

import 'load_announcement.dart' show spokenZone;
import 'parcel_observations.dart';
import 'stop_code.dart';
import 'walk_groups.dart';

/// RB-RUTA-041 (approved by Danny, 03/12/2026): when the van moves off
/// towards the next stop, the phone says it without a touch:
/// «Próxima parada, á, 1. Tienes 3 entregas. Uno es voluminoso.»
///
/// Only the stop ID, the number of packages and what the rider noted about
/// the packages: never the address, the recipient or the package code
/// (DEC-2026-008, DEC-2026-009).
///
/// Danny, 05-12-2026: two notices with the same content. When the van moves
/// off: «En la próxima parada, á 1, tienes 3 paquetes en portales 1, 3 y 5.
/// Aparca cerca del 3. Uno es voluminoso.» Near the stop
/// ([arrived]): «Has llegado. En esta parada, á 1, tienes…».
String nextStopAnnouncement(List<Map<String, dynamic>> jobs, {bool arrived = false}) {
  final codes = stopCodesFor(jobs);
  final parts = <String>[];
  if (arrived) parts.add('Has llegado.');
  var where = arrived ? 'En esta parada' : 'En la próxima parada';
  if (codes.isNotEmpty) {
    final code = codes.first;
    final dash = code.lastIndexOf('-');
    final zone = dash < 0 ? '' : code.substring(0, dash);
    final number = int.tryParse(code.substring(dash + 1)) ?? code.substring(dash + 1);
    final said = spokenZone(zone);
    where = '$where, ${said.isEmpty ? '' : '$said '}$number,';
  }
  // RB-RUTA-042: a group of portals on foot says where to park.
  final byStop = <String, List<Map<String, dynamic>>>{};
  for (final job in jobs) {
    if (job['stop'] is String) byStop.putIfAbsent(job['stop'] as String, () => []).add(job);
  }
  // Danny, 05-12-2026: «tienes 6 paquetes en portales 2, 3 y 5. Aparca
  // cerca del 2.» The old «A pie:» was read by the voice as «ap».
  WalkGroup? group;
  if (byStop.length > 1) {
    final groups = walkGroups(byStop.keys.toList(), byStop);
    if (groups.length == 1 && groups.single.stops.length == byStop.length) group = groups.single;
  }
  final pickups = jobs.where((j) => j['kind'] == 'pickup').length;
  final deliveries = jobs.length - pickups;
  String count(int n, String one, String many) => n == 1 ? '1 $one' : '$n $many';
  final kinds = [
    if (deliveries > 0) count(deliveries, 'entrega', 'entregas'),
    if (pickups > 0) count(pickups, 'recogida', 'recogidas'),
  ].join(' y ');
  if (group == null) {
    parts.add('$where tienes $kinds.');
  } else {
    final p = group.portals;
    final what = pickups == 0 ? count(jobs.length, 'paquete', 'paquetes') : kinds;
    parts.add('$where tienes $what en portales '
        '${p.sublist(0, p.length - 1).join(', ')} y ${p.last}.');
    parts.add('Aparca cerca del ${group.anchor}.');
  }
  for (final entry in parcelObservationTags.entries) {
    final n = jobs.where((j) => observationTagsOf(j).contains(entry.key)).length;
    if (n == 0) continue;
    parts.add(jobs.length == 1
        ? 'Es ${entry.value.one}.'
        : n == 1 ? 'Uno es ${entry.value.one}.' : '$n son ${entry.value.many}.');
  }
  // F4: the tightest window of the stop («Antes de las 14:00.»).
  if (stopWindowOf(jobs) case final w?) parts.add('${w.label}.');
  final texts = [
    for (final job in jobs)
      if (job['observationsEnabled'] == true && '${job['observations'] ?? ''}'.trim().isNotEmpty)
        '${job['observations']}'.trim(),
  ];
  for (final text in texts.take(2)) {
    parts.add(speakableObservation(text) ? 'Observación: $text.' : 'Tiene una observación.');
  }
  return parts.join(' ');
}

/// Decides when the van has moved off towards a stop: speed over 10 km/h for
/// 3 seconds, or more than 50 m from where that stop became the next one.
/// Uses the positions the delivery already reads (no new permission). Each
/// stop is announced once.
class DepartureWatch {
  static const minSpeed = 10 / 3.6; // m/s
  static const minMoving = Duration(seconds: 3);
  static const minDistance = 50.0; // metres

  String? _stop, _announced;
  ({double lat, double lon})? _from;
  DateTime? _movingSince;

  /// Returns true once, when the announcement for [stop] is due.
  bool update({required String? stop, required double lat, required double lon,
      required double speed, required DateTime at}) {
    if (stop == null || stop == _announced) return false;
    if (stop != _stop) {
      _stop = stop;
      _from = (lat: lat, lon: lon);
      _movingSince = null;
    }
    if (speed >= minSpeed) {
      _movingSince ??= at;
    } else {
      _movingSince = null;
    }
    final moved = _movingSince != null && at.difference(_movingSince!) >= minMoving;
    final far = distanceMetres(_from!.lat, _from!.lon, lat, lon) > minDistance;
    if (!moved && !far) return false;
    _announced = stop;
    return true;
  }

  static double distanceMetres(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371000.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1), dLon = rad(lon2 - lon1);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
    return 2 * r * math.asin(math.min(1, math.sqrt(a)));
  }
}
