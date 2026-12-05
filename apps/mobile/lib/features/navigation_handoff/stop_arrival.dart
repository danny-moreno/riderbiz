import '../postal/address_pattern.dart';
import '../route_optimization/route_optimization_models.dart';
import '../workspace/stop_code.dart';
import '../workspace/walk_groups.dart';

/// RB-NAV-001 (aprobado por Danny, 04-12-2026): «Navegar» en el reparto real
/// y aviso de llegada que abre la parada.
///
/// Todo lo de este archivo es puro (sin plataforma) para poder probarlo.

/// Destino que se entrega al navegador externo: solo coordenadas.
class StopNavigationTarget {
  const StopNavigationTarget({
    required this.stop,
    required this.destination,
    required this.approximate,
  });

  /// Parada de RiderBiz cuya posición se usa (el portal donde se aparca en
  /// un grupo a pie).
  final String stop;
  final RouteCoordinate destination;

  /// La posición es la de la calle, no la del portal: se avisa con
  /// «Posición aproximada» antes de abrir el navegador.
  final bool approximate;
}

/// Elige la coordenada de la parada [jobs] (paquetes pendientes de la parada
/// actual o de su grupo a pie, en orden de ruta).
///
/// - Solo coordenadas verificadas (`coordinatesVerified`, o sintéticas de la
///   jornada simulada), nunca texto.
/// - Con grupo a pie, primero el portal donde se aparca ([parkAtPortal]).
/// - Sin ninguna coordenada verificada devuelve `null`: no se navega.
StopNavigationTarget? navigationTargetFor(
  List<Map<String, dynamic>> jobs, {
  String? parkAtPortal,
}) {
  final byStop = <String, List<Map<String, dynamic>>>{};
  for (final job in jobs) {
    if (job['stop'] is String) {
      byStop.putIfAbsent(job['stop'] as String, () => []).add(job);
    }
  }
  bool parks(String stop) {
    if (parkAtPortal == null) return false;
    final portal = addressPattern('${byStop[stop]!.first['address'] ?? ''}')
        .portal
        .trim()
        .toUpperCase();
    return portal.isNotEmpty && portal == parkAtPortal.trim().toUpperCase();
  }

  final order = [
    ...byStop.keys.where(parks),
    ...byStop.keys.where((stop) => !parks(stop)),
  ];
  for (final stop in order) {
    for (final job in byStop[stop]!) {
      // Simulation fixtures carry synthetic positions (as stopAtLocation).
      if (job['coordinatesVerified'] != true && job['fixture'] != true) continue;
      final lat = job['lat'], lon = job['lon'];
      if (lat is! num || lon is! num || !lat.isFinite || !lon.isFinite ||
          lat.abs() > 90 || lon.abs() > 180) {
        continue;
      }
      return StopNavigationTarget(
        stop: stop,
        destination: RouteCoordinate(
          latitude: lat.toDouble(),
          longitude: lon.toDouble(),
        ),
        approximate: byStop[stop]!.any((j) => j['positionApproximate'] == true),
      );
    }
  }
  return null;
}

/// Aviso de llegada. Se ve en la pantalla de bloqueo: solo el ID fijo de la
/// parada (RB-RUTA-040 P1) y el número de paquetes. Nunca calle, nombre,
/// piso, observaciones ni código de paquete.
class ArrivalNotice {
  const ArrivalNotice({
    required this.id,
    required this.stop,
    required this.title,
    required this.body,
  });

  /// Identificador estable de la notificación (no lleva datos de la parada).
  final int id;

  /// Parada que se abre al tocar el aviso. Solo vive en memoria: no viaja en
  /// la notificación.
  final String stop;
  final String title;
  final String body;

  /// [jobs]: paquetes pendientes de la parada (o de su grupo a pie).
  static ArrivalNotice? of(String stop, List<Map<String, dynamic>> jobs) {
    final pending = jobs.where((j) => j['status'] == 'pending').toList();
    if (pending.isEmpty) return null;
    final codes = stopCodesFor(pending);
    return ArrivalNotice(
      id: notificationIdFor(stop),
      stop: stop,
      title: codes.isEmpty
          ? 'Has llegado a la parada'
          : 'Has llegado a la parada ${codes.join(' · ')}',
      body: '${pending.length} ${pending.length == 1 ? 'paquete' : 'paquetes'}'
          '${walkLineOf(pending) == null ? '' : ' · ${walkLineOf(pending)}'}',
    );
  }

  /// Danny, 05-12-2026: RiderBiz is behind Maps while driving, so a group on
  /// foot says over Maps where to park: «Aparca cerca del 3 · A pie: 1 · 3 ·
  /// 5». Only portal numbers, never the street or the recipient.
  static String? walkLineOf(List<Map<String, dynamic>> pending) {
    final byStop = <String, List<Map<String, dynamic>>>{};
    for (final job in pending) {
      if (job['stop'] is String) byStop.putIfAbsent(job['stop'] as String, () => []).add(job);
    }
    if (byStop.length < 2) return null;
    final groups = walkGroups(byStop.keys.toList(), byStop);
    if (groups.length != 1 || groups.single.stops.length != byStop.length) return null;
    final group = groups.single;
    return 'Aparca cerca del ${group.anchor} · A pie: ${group.portals.join(' · ')}';
  }

  /// FNV-1a de 32 bits recortado a entero positivo: estable entre arranques
  /// (`String.hashCode` no lo garantiza).
  static int notificationIdFor(String stop) {
    var hash = 0x811c9dc5;
    for (final unit in stop.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    // 0 y 1 quedan libres para otros avisos de la app.
    return (hash & 0x7fffffff) | 0x100;
  }
}

/// Una sola notificación por parada en la jornada: releer la posición, dar
/// vueltas a la manzana o volver a la parada no repite el aviso.
class ArrivalNoticeGate {
  final _noticed = <String>{};
  final _shown = <int, String>{};

  /// `true` solo la primera vez que se pide para [stop].
  bool claim(String stop) => _noticed.add(stop);

  /// Recuerda qué parada abre cada notificación mostrada.
  void shown(ArrivalNotice notice) => _shown[notice.id] = notice.stop;

  /// Parada de una notificación tocada, o `null` si no es de esta jornada.
  String? stopOf(int id) => _shown[id];

  /// Notificaciones visibles de alguna de [stops] (para retirarlas al
  /// confirmar las entregas). Las olvida.
  List<int> takeShownFor(Iterable<String> stops) {
    final wanted = stops.toSet();
    final ids = [
      for (final entry in _shown.entries)
        if (wanted.contains(entry.value)) entry.key,
    ];
    ids.forEach(_shown.remove);
    return ids;
  }

  /// Todas las visibles (al volver a preparación o cerrar la jornada).
  List<int> takeAllShown() {
    final ids = _shown.keys.toList();
    _shown.clear();
    return ids;
  }

  void reset() {
    _noticed.clear();
    _shown.clear();
  }
}
