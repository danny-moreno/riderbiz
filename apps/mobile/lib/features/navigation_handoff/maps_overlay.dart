import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/riderbiz_palette.dart';

import '../workspace/parcel_observations.dart';
import '../workspace/stop_code.dart';
import '../workspace/walk_groups.dart';

/// RB-NAV-002 (diseño aprobado por Danny, 05-12-2026): avisos encima de
/// Google Maps mientras se reparte.
///
/// 1. Permiso «Mostrar sobre otras apps», pedido una sola vez al primer
///    «Empezar reparto» y desactivable en Ajustes.
/// 2. Al arrancar hacia la parada: franja de 8 s sin botones.
/// 3. En marcha: solo una burbuja con el ID de la parada y los paquetes.
/// 4. A 50 m de la parada y con la furgoneta detenida: tarjeta de llegada con
///    «Abrir parada». Sustituye a la notificación cuando hay permiso.
///
/// Lo que sale encima de Maps es solo el ID fijo de la parada, el número de
/// paquetes, los portales del grupo a pie y las etiquetas del paquete. Nunca
/// calle, destinatario, piso, código de paquete ni el texto de las
/// observaciones (solo cuántas hay). Todo este bloque es puro para probarlo.
class MapsOverlayContent {
  const MapsOverlayContent({
    required this.stop,
    required this.code,
    required this.packages,
    required this.grouped,
    required this.countLine,
    required this.stripLine,
    required this.park,
    required this.chips,
  });

  /// Parada de RiderBiz que abre la tarjeta. Solo vive en memoria: no se
  /// envía a la vista nativa.
  final String stop;

  /// ID fijo de la parada (RB-RUTA-040), o vacío si aún no lo tiene.
  final String code;
  final int packages;

  /// Grupo de portales a pie (RB-RUTA-042): borde y etiqueta magenta.
  final bool grouped;

  /// «6 paquetes en portal 1, 3, 5» o «2 entregas · 1 recogida».
  final String countLine;

  /// Segunda línea de la franja de salida.
  final String stripLine;

  /// «Aparca cerca del 3» en un grupo a pie.
  final String? park;

  /// «1 voluminoso», «2 frágiles», «1 observación».
  final List<({String icon, String label})> chips;

  /// Danny, 05-12-2026: la tarjeta de llegada y «Has llegado» esperan a la
  /// furgoneta detenida (por debajo de 2 km/h).
  static const stoppedSpeed = 2 / 3.6; // m/s

  /// Sin posiciones nuevas durante este tiempo dentro de los 50 m, la
  /// furgoneta está parada: el GPS solo avisa cada 10 m recorridos.
  static const stoppedAfter = Duration(seconds: 4);

  static String _count(int n, String one, String many) => n == 1 ? '1 $one' : '$n $many';

  /// [jobs]: paquetes de la parada o de su grupo a pie, en orden de ruta.
  /// Solo cuentan los pendientes; sin ninguno devuelve `null`.
  static MapsOverlayContent? of(String stop, List<Map<String, dynamic>> jobs) {
    final pending = jobs.where((j) => j['status'] == 'pending').toList();
    if (pending.isEmpty) return null;
    final byStop = <String, List<Map<String, dynamic>>>{};
    for (final job in pending) {
      if (job['stop'] is String) byStop.putIfAbsent(job['stop'] as String, () => []).add(job);
    }
    WalkGroup? group;
    if (byStop.length > 1) {
      final groups = walkGroups(byStop.keys.toList(), byStop);
      if (groups.length == 1 && groups.single.stops.length == byStop.length) {
        group = groups.single;
      }
    }
    final pickups = pending.where((j) => j['kind'] == 'pickup').length;
    final deliveries = pending.length - pickups;
    final kinds = [
      if (deliveries > 0) _count(deliveries, 'entrega', 'entregas'),
      if (pickups > 0) _count(pickups, 'recogida', 'recogidas'),
    ];
    final park = group == null ? null : 'Aparca cerca del ${group.anchor}';
    final notes = pending.where((j) =>
        j['observationsEnabled'] == true && '${j['observations'] ?? ''}'.trim().isNotEmpty).length;
    return MapsOverlayContent(
      stop: stop,
      // The first ID, as the voice says it: a group is one stop for the rider.
      code: stopCodesFor(pending).firstOrNull ?? '',
      packages: pending.length,
      grouped: group != null,
      countLine: group == null
          ? kinds.join(' · ')
          : '${_count(pending.length, 'paquete', 'paquetes')} en portal ${group.portals.join(', ')}',
      stripLine: group == null
          ? kinds.join(' · ')
          : '${kinds.join(' y ')} agrupadas · $park',
      park: park,
      chips: [
        for (final entry in parcelObservationTags.entries)
          if (pending.where((j) => observationTagsOf(j).contains(entry.key)).length case final n when n > 0)
            (
              icon: entry.key == 'bulky' ? 'bulky' : 'tag',
              label: n == 1
                  ? '1 ${entry.value.label.toLowerCase()}'
                  : '$n ${entry.value.many}',
            ),
        if (notes > 0) (icon: 'note', label: _count(notes, 'observación', 'observaciones')),
      ],
    );
  }

  String get _title => code.isEmpty ? 'Parada' : code;

  /// Datos que recibe la vista nativa. Sin [stop]: la parada se busca en
  /// memoria al tocar la tarjeta.
  Map<String, Object?> payload({required bool dark}) => {
    'dark': dark,
    'code': _title,
    'packages': packages,
    'grouped': grouped,
    'countLine': countLine,
    'stripTitle': 'Próxima parada · $_title',
    'stripLine': stripLine,
    'park': park,
    'chips': [for (final chip in chips) {'icon': chip.icon, 'label': chip.label}],
    'describeBubble': 'Parada $_title, ${_count(packages, 'paquete', 'paquetes')}. '
        'Toca para abrir RiderBiz.',
  };
}

/// Resultado de mostrar algo encima de Maps. Con [notShown] se usa la
/// notificación de siempre.
enum MapsOverlayResult {
  shown,
  /// Sin el permiso «Mostrar sobre otras apps».
  permissionRequired,
  /// Pantalla bloqueada: la tarjeta no se muestra en el bloqueo.
  locked,
  unavailable;

  bool get notShown => this != shown;

  static MapsOverlayResult parse(Object? value) => switch (value) {
    'shown' => shown,
    'permission_required' => permissionRequired,
    'locked' => locked,
    _ => unavailable,
  };
}

/// Superficie nativa (Android). Interfaz propia para sustituirla en pruebas.
abstract interface class MapsOverlay {
  /// Solo Android tiene «Mostrar sobre otras apps».
  bool get supported;

  /// [onOpened]: el repartidor tocó la tarjeta, la burbuja o «Abrir parada».
  void listen(VoidCallback onOpened);

  Future<bool> canDraw();

  Future<void> openSettings();

  /// Franja de salida 8 s; después queda la burbuja.
  Future<MapsOverlayResult> showDeparture(MapsOverlayContent content, {required bool dark});

  Future<MapsOverlayResult> showBubble(MapsOverlayContent content, {required bool dark});

  Future<MapsOverlayResult> showArrival(MapsOverlayContent content, {required bool dark});

  Future<void> hide();
}

class PlatformMapsOverlay implements MapsOverlay {
  PlatformMapsOverlay({bool? android}) : supported = android ?? Platform.isAndroid;

  static const _channel = MethodChannel('riderbiz/overlay');

  @override
  final bool supported;

  @override
  void listen(VoidCallback onOpened) {
    if (!supported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'opened') onOpened();
    });
  }

  @override
  Future<bool> canDraw() async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('canDraw') ?? false;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> openSettings() async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<void>('openSettings');
    } on Object {
      // Ajustes no disponibles: se sigue con la notificación.
    }
  }

  Future<MapsOverlayResult> _show(String kind, MapsOverlayContent content, bool dark) async {
    if (!supported) return MapsOverlayResult.unavailable;
    try {
      return MapsOverlayResult.parse(await _channel.invokeMethod<String>(
          'show', {'kind': kind, ...content.payload(dark: dark)}));
    } on Object {
      return MapsOverlayResult.unavailable;
    }
  }

  @override
  Future<MapsOverlayResult> showDeparture(MapsOverlayContent content, {required bool dark}) =>
      _show('strip', content, dark);

  @override
  Future<MapsOverlayResult> showBubble(MapsOverlayContent content, {required bool dark}) =>
      _show('bubble', content, dark);

  @override
  Future<MapsOverlayResult> showArrival(MapsOverlayContent content, {required bool dark}) =>
      _show('arrival', content, dark);

  @override
  Future<void> hide() async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<void>('hide');
    } on Object {
      // Nada que ocultar.
    }
  }
}

/// Hoja del permiso, una sola vez al primer «Empezar reparto». Devuelve
/// `true` con «Activar» y `false` con «Ahora no, usar notificación».
class MapsOverlayPermissionSheet extends StatelessWidget {
  const MapsOverlayPermissionSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final p = RiderBizPalette.of(context);
    final t = Theme.of(context).textTheme;
    return SafeArea(child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(Icons.picture_in_picture_alt, color: p.foreground, size: 28),
          const SizedBox(width: 10),
          Expanded(child: Semantics(header: true, child: Text('Avisos encima de Maps',
              style: t.titleLarge?.copyWith(color: p.foreground, fontWeight: FontWeight.w700)))),
        ]),
        const SizedBox(height: 12),
        Text('Al llegar a la parada verás qué entregar y dónde aparcar sin salir del navegador.',
            style: t.bodyLarge?.copyWith(color: p.foreground)),
        const SizedBox(height: 8),
        Text('Android te pedirá activar «Mostrar sobre otras apps» para RiderBiz. Solo se usa durante el reparto. '
            'La tarjeta no muestra calles ni destinatarios.', style: t.bodyMedium?.copyWith(color: p.muted)),
        const SizedBox(height: 20),
        SizedBox(width: double.infinity, height: 52, child: FilledButton(
          key: const Key('maps-overlay-activate'),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Activar', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)))),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, height: 48, child: TextButton(
          key: const Key('maps-overlay-later'),
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Ahora no, usar notificación'))),
      ]),
    ));
  }
}
