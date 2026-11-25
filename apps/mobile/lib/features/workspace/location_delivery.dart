import 'package:geolocator/geolocator.dart';
import '../route_optimization/route_optimization_models.dart';

/// Location only selects a stop. No status or financial fields are mutated.
String? stopAtLocation(List<Map<String, dynamic>> jobs, RouteCoordinate? position,
  {required DateTime? observedAt, required double accuracy,
   DateTime? now, double radiusMeters = 50}) {
  final instant = now ?? DateTime.now();
  if (position == null || observedAt == null || !accuracy.isFinite || accuracy > 50 ||
      instant.difference(observedAt).abs() > const Duration(seconds: 30)) {
    return null;
  }
  String? nearest;
  var distance = radiusMeters;
  for (final job in jobs) {
    if (job['status'] != 'pending' ||
        (job['coordinatesVerified'] != true && job['fixture'] != true)) {
      continue;
    }
    final lat = job['lat'], lon = job['lon'];
    if (lat is! num || lon is! num || !lat.isFinite || !lon.isFinite ||
        lat.abs() > 90 || lon.abs() > 180 || job['stop'] is! String) {
      continue;
    }
    final meters = Geolocator.distanceBetween(position.latitude, position.longitude,
      lat.toDouble(), lon.toDouble());
    if (meters < distance) { nearest = job['stop'] as String; distance = meters; }
  }
  return nearest;
}
