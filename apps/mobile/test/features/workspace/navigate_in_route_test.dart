import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart'
    show RiderBizDatabase;
import 'package:riderbiz_mobile/features/navigation_handoff/arrival_notifications.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/maps_overlay.dart';
import 'package:riderbiz_mobile/features/simulation/simulated_gps.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/navigation_app.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/navigation_launcher.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/navigator_audio.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/stop_arrival.dart';
import 'package:riderbiz_mobile/features/route_optimization/accepted_route_store.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_port.dart';
import 'package:riderbiz_mobile/features/workspace/native_route_engine.dart';
import 'package:riderbiz_mobile/features/workspace/workday_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

/// RB-NAV-001, integración en el reparto (aprobada por Danny, 04-12-2026).
/// Datos sintéticos: ninguna dirección real.

class _OfflineTiles extends TileProvider {
  static final Uint8List bytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgYGBgAAAABQABpfZFQAAAAABJRU5ErkJggg==',
  );
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(bytes);
}

class _Engine extends NativeRouteEngine {
  _Engine(RiderBizDatabase database) : super(database: database);
  @override
  Future<AcceptedRouteSnapshot?> load(WorkspaceStore store) async => null;
  @override
  Future<RouteCandidate> calculate(RouteOptimizationRequest input,
      RouteOptimizationCancellationSignal signal) async => RouteCandidate(
    stopOrder: input.plan.stops.map((stop) => stop.id).toList(),
    vehicleLegs: const [],
    metrics: RouteMetrics(distanceMeters: 1000,
        travelDuration: const Duration(minutes: 10),
        serviceDuration: const Duration(minutes: 20),
        calculationDuration: const Duration(milliseconds: 1)),
    explanation: const OptimizationExplanation(summary: 'Prueba'),
  );
  @override
  Future<List<RouteCoordinate>> geometry(List<Map<String, dynamic>> jobs,
      List<String> order, RouteCoordinate start) async => [start];
}

class _Opener implements ExternalUrlOpener {
  final opened = <Uri>[];
  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}

class _Notices implements ArrivalNotifications {
  final shown = <ArrivalNotice>[];
  final dismissed = <int>[];
  var prepared = 0;
  @override
  Future<void> prepare(void Function(int id) onTap) async => prepared++;
  @override
  Future<void> show(ArrivalNotice notice) async => shown.add(notice);
  @override
  Future<void> dismiss(int id) async => dismissed.add(id);
}

class _Overlay implements MapsOverlay {
  _Overlay({this.allowed = true});
  bool allowed;
  final shown = <(String, MapsOverlayContent)>[];
  var hidden = 0, settings = 0;
  VoidCallback? onOpened;
  @override
  bool get supported => true;
  @override
  void listen(VoidCallback onOpened) => this.onOpened = onOpened;
  @override
  Future<bool> canDraw() async => allowed;
  @override
  Future<void> openSettings() async => settings++;
  Future<MapsOverlayResult> _add(String kind, MapsOverlayContent c) async {
    if (!allowed) return MapsOverlayResult.permissionRequired;
    shown.add((kind, c));
    return MapsOverlayResult.shown;
  }
  @override
  Future<MapsOverlayResult> showDeparture(MapsOverlayContent c, {required bool dark}) => _add('strip', c);
  @override
  Future<MapsOverlayResult> showBubble(MapsOverlayContent c, {required bool dark}) => _add('bubble', c);
  @override
  Future<MapsOverlayResult> showArrival(MapsOverlayContent c, {required bool dark}) => _add('arrival', c);
  @override
  Future<void> hide() async => hidden++;
}

class _Gps implements SimulatedGps {
  _Gps(this.result);
  final SimulatedGpsStart result;
  final pushes = <(RouteCoordinate, double)>[];
  var stopped = 0;
  @override
  Future<SimulatedGpsStart> start() async => result;
  @override
  Future<void> push(RouteCoordinate at, {required double speed, required double bearing}) async =>
      pushes.add((at, speed));
  @override
  Future<void> stop() async => stopped++;
}

Map<String, dynamic> _job(int id, String stop, String street, int portal,
    double lat, double lon, String floor) => {
  'id': id, 'kind': 'delivery', 'status': 'pending', 'zone': 'A1',
  'stop': stop, 'address': 'Calle $street $portal, $floor', 'cp': '31610',
  'lat': lat, 'lon': lon, 'observationsEnabled': false, 'observations': '',
  'fixture': true,
};

// Tres paradas en calles distintas: sin grupos a pie.
List<Map<String, dynamic>> _workload() => [
  _job(1, 'p-1', 'Sintetica Uno', 1, 42.8101, -1.6401, '1A'),
  _job(2, 'p-1', 'Sintetica Uno', 1, 42.8101, -1.6401, '2B'),
  _job(3, 'p-2', 'Sintetica Dos', 8, 42.8202, -1.6502, '1A'),
  _job(4, 'p-3', 'Sintetica Tres', 4, 42.8303, -1.6603, '1A'),
];

/// The navigator talks until [talking] is false; then each read is 5 s later.
class _NavAudio implements NavigatorAudio {
  bool talking = true;
  int _after = 0;
  @override
  Future<NavigatorAudioState> state() async => talking
      ? (available: true, active: true, sinceEndMs: -1)
      : (available: true, active: false, sinceEndMs: 5000 * _after++);
}

Future<(_Opener, _Notices, WorkspaceStore)> _openRoute(WidgetTester tester,
    {MapsOverlay? overlay, String overlayChoice = 'ask', SimulatedGps? gps,
    String navigator = 'google_maps', NavigatorAudio? navigatorAudio}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  final store = WorkspaceStore(memoryOnly: true)
    ..mapsOverlay = overlayChoice
    ..navigator = navigator;
  await store.replaceWorkload(_workload(), 'SIM-NAV');
  final opener = _Opener();
  final notices = _Notices();
  await tester.pumpWidget(MaterialApp(
    theme: riderBizTheme(brightness: Brightness.light),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: child!),
    home: WorkdayScreen(
      store: store, database: db, engine: _Engine(db), simulation: true,
      mapTileProvider: _OfflineTiles(),
      navigationLauncher: NavigationLauncher(
          opener: opener, platform: NavigationPlatform.android),
      arrivalNotifications: notices,
      mapsOverlay: overlay,
      simulatedGps: gps,
      navigatorAudio: navigatorAudio,
    ),
  ));
  await tester.pumpAndSettle();
  final prepare = find.text('Preparar ruta');
  await tester.ensureVisible(prepare);
  await tester.pumpAndSettle();
  await tester.tap(prepare);
  await tester.pump(const Duration(milliseconds: 1600));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('route-accept-optimization')));
  await tester.pumpAndSettle();
  return (opener, notices, store);
}

Future<void> _deliverCard(WidgetTester tester, int id) async {
  final card = find.byKey(ValueKey('parcel-actions-$id'));
  await tester.ensureVisible(card);
  await tester.pumpAndSettle();
  await tester.tap(find.descendant(of: card, matching: find.text('Entregado')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('confirm-parcel-result')));
  await tester.pumpAndSettle();
}

Future<void> _openCurrentStop(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('next-stop-open-packages')).first);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('RB-NAV-003: con Waze elegido, «Empezar reparto» abre Waze', (tester) async {
    final (opener, _, _) = await _openRoute(tester, navigator: 'waze');
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    expect(opener.opened.single.toString(), 'waze://?ll=42.810100,-1.640100&navigate=yes');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('RB-SIM-003: RiderBiz mueve el GPS del móvil, para en la parada y lo devuelve al terminar',
      (tester) async {
    final gps = _Gps(SimulatedGpsStart.started);
    final (_, notices, _) = await _openRoute(tester, gps: gps, overlayChoice: 'off');
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    // The first position goes out at once, before the navigator computes its route.
    expect(gps.pushes, isNotEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    for (var s = 0; s < 120; s++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(gps.pushes.map((p) => p.$2).reduce((a, b) => a > b ? a : b), closeTo(30 / 3.6, .01));
    expect(notices.shown.map((n) => n.stop), ['p-1']);
    // Stopped at the stop: the GPS keeps coming, at 0 km/h.
    final last = gps.pushes.length;
    await tester.pump(const Duration(seconds: 3));
    expect(gps.pushes.length, greaterThan(last));
    expect(gps.pushes.last.$2, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox());
    expect(gps.stopped, greaterThanOrEqualTo(1));
  });

  testWidgets('RB-SIM-003: sin elegir RiderBiz como app de ubicación simulada, la furgoneta virtual de siempre',
      (tester) async {
    final gps = _Gps(SimulatedGpsStart.notMockApp);
    final (_, notices, _) = await _openRoute(tester, gps: gps, overlayChoice: 'off');
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    for (var s = 0; s < 80; s++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(gps.pushes, isEmpty);
    expect(notices.shown.map((n) => n.stop), ['p-1']);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Danny 05-12-2026: la tarjeta espera 5 s a que calle el navegador',
      (tester) async {
    final overlay = _Overlay();
    final audio = _NavAudio();
    await _openRoute(tester, overlay: overlay, overlayChoice: 'on', navigatorAudio: audio);
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    for (var s = 0; s < 80; s++) {
      await tester.pump(const Duration(seconds: 1));
    }
    // Stopped at the stop, but the navigator is still talking.
    expect(overlay.shown.map((e) => e.$1), isNot(contains('arrival')));
    audio.talking = false;
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 3));
    expect(overlay.shown.map((e) => e.$1), isNot(contains('arrival')));
    await tester.pump(const Duration(seconds: 2));
    expect(overlay.shown.last.$1, 'arrival');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('RB-NAV-002: con el permiso, franja al salir, burbuja y tarjeta al parar en vez de la notificación',
      (tester) async {
    final overlay = _Overlay();
    final (_, notices, _) = await _openRoute(tester, overlay: overlay, overlayChoice: 'on');
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(overlay.shown.first.$1, 'bubble');
    for (var s = 0; s < 80; s++) {
      await tester.pump(const Duration(seconds: 1));
    }
    final kinds = overlay.shown.map((e) => e.$1).toList();
    expect(kinds, contains('strip'));
    // At 30 km/h inside the 50 m it waits; stopped 10 m away, the card.
    expect(kinds.last, 'arrival');
    expect(kinds.where((k) => k == 'arrival'), hasLength(1));
    final card = overlay.shown.last.$2;
    expect(card.stop, 'p-1');
    expect(card.countLine, '2 entregas');
    expect(card.payload(dark: false).toString(), isNot(contains('Sintetica')));
    // The card replaces the notification.
    expect(notices.shown, isEmpty);
    // Tapping it opens the stop in RiderBiz.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    overlay.onOpened!();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('parcel-actions-1')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('RB-NAV-002: sin permiso se usa la notificación de siempre', (tester) async {
    final overlay = _Overlay(allowed: false);
    final (_, notices, _) = await _openRoute(tester, overlay: overlay, overlayChoice: 'on');
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    for (var s = 0; s < 80; s++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(overlay.shown, isEmpty);
    expect(notices.shown.map((n) => n.stop), ['p-1']);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('RB-NAV-002: el permiso se pide una vez; «Ahora no» no vuelve a preguntar', (tester) async {
    final overlay = _Overlay(allowed: false);
    final (opener, _, store) = await _openRoute(tester, overlay: overlay);
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    expect(find.text('Avisos encima de Maps'), findsOneWidget);
    expect(opener.opened, isEmpty);
    await tester.tap(find.byKey(const Key('maps-overlay-later')));
    await tester.pumpAndSettle();
    expect(store.mapsOverlay, 'off');
    expect(overlay.settings, 0);
    expect(opener.opened, hasLength(1));
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    expect(find.text('Avisos encima de Maps'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('RB-NAV-002: «Activar» abre el ajuste y sigue al volver', (tester) async {
    final overlay = _Overlay(allowed: false);
    final (opener, _, store) = await _openRoute(tester, overlay: overlay);
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('maps-overlay-activate')));
    await tester.pumpAndSettle();
    expect(store.mapsOverlay, 'on');
    expect(overlay.settings, 1);
    expect(opener.opened, isEmpty);
    overlay.allowed = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(opener.opened, hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('optimizar no abre nada; «Empezar reparto» abre la primera parada',
      (tester) async {
    final (opener, notices, _) = await _openRoute(tester);
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(opener.opened, isEmpty);
    final start = find.byKey(const Key('next-stop-navigate'));
    expect(find.descendant(of: start, matching: find.text('Empezar reparto')),
        findsOneWidget);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(opener.opened.single.toString(),
        'google.navigation:q=42.810100,-1.640100&mode=d');
    // Simulación (Danny, 05-12-2026): los mismos avisos que en la calle.
    expect(notices.prepared, 1);
    expect(find.descendant(of: start, matching: find.text('Continuar reparto')),
        findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('jornada simulada: el recorrido virtual avisa al llegar con Maps delante',
      (tester) async {
    final said = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('riderbiz/voice'), (call) async {
      if (call.method == 'speak') said.add('${(call.arguments as Map)['text']}');
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('riderbiz/voice'), null));
    final (_, notices, _) = await _openRoute(tester);
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    // Maps delante: RiderBiz queda en segundo plano.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    // Unos 530 m hasta la primera parada a 30 km/h: algo más de un minuto.
    for (var s = 0; s < 40; s++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(notices.shown, isEmpty);
    for (var s = 0; s < 40; s++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(notices.shown.map((n) => n.stop), ['p-1']);
    expect(notices.shown.single.body, '2 paquetes');
    // Danny, 05-12-2026: the first stop before «Empezar reparto»; nothing on
    // the way with Maps in front; at the stop, stopped, «Has llegado…».
    expect(said, hasLength(2));
    expect(said.first, startsWith('En la próxima parada'));
    expect(said.last, startsWith('Has llegado. En esta parada'));
    expect(said.last, contains('tienes 2 entregas.'));
    expect(said.join(' '), isNot(contains('Sintetica')));
    // Espera en la parada: no avisa dos veces ni sigue a la siguiente.
    for (var s = 0; s < 20; s++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(notices.shown, hasLength(1));
    expect(said, hasLength(2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Danny 05-12-2026: el último paquete no abre el navegador; '
      'la siguiente parada se dice al volver a RiderBiz', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('riderbiz/voice'), (call) async {
      calls.add(call.method == 'speak' ? '${(call.arguments as Map)['text']}' : call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('riderbiz/voice'), null));
    final (opener, _, store) = await _openRoute(tester);
    // The first stop is said before «Empezar reparto».
    expect(calls.where((c) => c.startsWith('En la próxima parada')), hasLength(1));
    calls.clear();
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    expect(opener.opened, hasLength(1));

    await _openCurrentStop(tester);
    await _deliverCard(tester, 1);
    await _deliverCard(tester, 2);
    expect(store.jobs.where((j) => j['stop'] == 'p-1')
        .every((j) => j['status'] == 'delivered'), isTrue);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    // Neither the navigator nor the voice: the rider is at the door.
    expect(find.byKey(const Key('auto-navigate-strip')), findsNothing);
    expect(opener.opened, hasLength(1));
    expect(calls.where((c) => c.startsWith('En la próxima parada')), isEmpty);
    // Screen off and back in the van: RiderBiz says the next stop, once.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.startsWith('En la próxima parada')), hasLength(1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.startsWith('En la próxima parada')), hasLength(1));
    // «Continuar reparto» cuts the voice and opens the navigator.
    expect(find.descendant(of: find.byKey(const Key('next-stop-navigate')),
        matching: find.text('Continuar reparto')), findsOneWidget);
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    expect(calls.last, 'stop');
    expect(opener.opened, hasLength(2));
    expect(opener.opened.last.toString(),
        'google.navigation:q=42.820200,-1.650200&mode=d');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sin «Empezar reparto» resolver la parada no abre el navegador',
      (tester) async {
    final (opener, _, _) = await _openRoute(tester);
    await _openCurrentStop(tester);
    await _deliverCard(tester, 1);
    await _deliverCard(tester, 2);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const Key('auto-navigate-strip')), findsNothing);
    expect(opener.opened, isEmpty);
    // Danny, 05-12-2026: a route with packages already resolved (also one
    // taken up again from yesterday) says «Continuar reparto».
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('next-stop-navigate')),
        matching: find.text('Continuar reparto')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
