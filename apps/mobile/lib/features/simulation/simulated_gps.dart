import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../route_optimization/route_optimization_models.dart';

/// RB-SIM-003 (Danny, 05-12-2026): pruebas de navegación con Maps o Waze.
///
/// En la jornada simulada de una build de pruebas, RiderBiz mueve el GPS del
/// móvil por las calles (en vez de Lockito), así que el navegador y RiderBiz
/// ven la misma furgoneta: sin saltos ni «Redirigiendo». Solo con paquetes de
/// ejemplo, nunca en una jornada real, y no guarda ninguna posición.
const simulatedGpsBuild = bool.fromEnvironment('SIM_GPS');

/// Resultado de arrancar el GPS simulado.
enum SimulatedGpsStart {
  started,
  /// RiderBiz no está elegida como «app de ubicación simulada».
  notMockApp,
  unavailable;

  static SimulatedGpsStart parse(Object? value) => switch (value) {
    'started' => started,
    'not_mock_app' => notMockApp,
    _ => unavailable,
  };
}

abstract interface class SimulatedGps {
  Future<SimulatedGpsStart> start();
  Future<void> push(RouteCoordinate at, {required double speed, required double bearing});
  Future<void> stop();
}

class PlatformSimulatedGps implements SimulatedGps {
  static const _channel = MethodChannel('riderbiz/sim-gps');

  @override
  Future<SimulatedGpsStart> start() async {
    if (!simulatedGpsBuild || !Platform.isAndroid) return SimulatedGpsStart.unavailable;
    try {
      return SimulatedGpsStart.parse(await _channel.invokeMethod<String>('start'));
    } on Object {
      return SimulatedGpsStart.unavailable;
    }
  }

  @override
  Future<void> push(RouteCoordinate at, {required double speed, required double bearing}) async {
    try {
      await _channel.invokeMethod<bool>('push', {
        'lat': at.latitude, 'lon': at.longitude, 'speed': speed, 'bearing': bearing,
      });
    } on Object {
      // The next second sends another one.
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on Object {
      // Nothing to stop.
    }
  }
}

double _metres(RouteCoordinate a, RouteCoordinate b) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(b.latitude - a.latitude), dLon = rad(b.longitude - a.longitude);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.latitude)) * math.cos(rad(b.latitude)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(h)));
}

double _bearing(RouteCoordinate a, RouteCoordinate b) {
  double rad(double d) => d * math.pi / 180;
  final y = math.sin(rad(b.longitude - a.longitude)) * math.cos(rad(b.latitude));
  final x = math.cos(rad(a.latitude)) * math.sin(rad(b.latitude)) -
      math.sin(rad(a.latitude)) * math.cos(rad(b.latitude)) * math.cos(rad(b.longitude - a.longitude));
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}

/// Recorrido por calles hasta la parada: avanza a 30 km/h, frena en los
/// últimos metros y se queda al final. Puro, para probarlo.
class RoadPath {
  RoadPath(List<RouteCoordinate> points)
    : points = points.length < 2 ? [...points, ...points] : points {
    var total = 0.0;
    _at.add(0);
    for (var i = 1; i < this.points.length; i++) {
      total += _metres(this.points[i - 1], this.points[i]);
      _at.add(total);
    }
    length = total;
  }

  static const cruise = 30 / 3.6; // m/s
  static const brakeFrom = 40.0; // metres before the end
  static const crawl = 1.5; // m/s, last metres

  final List<RouteCoordinate> points;
  final _at = <double>[];
  late final double length;
  double travelled = 0;

  bool get arrived => travelled >= length;

  /// Speed for the metres left: 30 km/h, slower over the last 40 m.
  double speedFor(double left) =>
      left >= brakeFrom ? cruise : math.max(crawl, cruise * left / brakeFrom);

  /// Moves [seconds] and returns the new position, speed and heading.
  ({RouteCoordinate at, double speed, double bearing}) advance(double seconds) {
    final speed = arrived ? 0.0 : speedFor(length - travelled);
    travelled = math.min(length, travelled + speed * seconds);
    var i = 1;
    while (i < _at.length - 1 && _at[i] < travelled) {
      i++;
    }
    final a = points[i - 1], b = points[i];
    final span = _at[i] - _at[i - 1];
    final f = span <= 0 ? 1.0 : ((travelled - _at[i - 1]) / span).clamp(0.0, 1.0);
    return (
      at: RouteCoordinate(
        latitude: a.latitude + (b.latitude - a.latitude) * f,
        longitude: a.longitude + (b.longitude - a.longitude) * f),
      speed: arrived ? 0.0 : speed,
      bearing: _bearing(a, b),
    );
  }
}

/// Recorrido por calles del motor de rutas del Mac (OSRM, puerto 5000 con
/// `adb reverse`). Sin él, línea recta: la prueba sigue.
Future<List<RouteCoordinate>> roadBetween(RouteCoordinate from, RouteCoordinate to) async {
  final uri = Uri.parse('http://127.0.0.1:5000/route/v1/driving/'
      '${from.longitude},${from.latitude};${to.longitude},${to.latitude}'
      '?overview=full&geometries=geojson&steps=false');
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 4)
    ..findProxy = (_) => 'DIRECT';
  try {
    final response = await (await client.getUrl(uri)).close().timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) return [from, to];
    final text = await response.transform(utf8.decoder).join().timeout(const Duration(seconds: 6));
    if (text.length > 2 * 1024 * 1024) return [from, to];
    final data = jsonDecode(text) as Map;
    if (data['code'] != 'Ok') return [from, to];
    final line = (((data['routes'] as List).first as Map)['geometry'] as Map)['coordinates'] as List;
    final road = [
      for (final p in line)
        RouteCoordinate(latitude: (p[1] as num).toDouble(), longitude: (p[0] as num).toDouble()),
    ];
    // From where the van is to the door: the road snaps both ends.
    return [from, ...road, to];
  } on Object {
    return [from, to];
  } finally {
    client.close(force: true);
  }
}
