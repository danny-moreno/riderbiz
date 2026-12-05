import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart'
    show RiderBizDatabase;
import 'package:riderbiz_mobile/features/navigation_handoff/arrival_notifications.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/navigation_app.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/navigation_launcher.dart';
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

Future<(_Opener, _Notices, WorkspaceStore)> _openRoute(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  final store = WorkspaceStore(memoryOnly: true);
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
    // Danny, 05-12-2026: two notices by voice, moving off and arriving.
    expect(said, hasLength(2));
    expect(said.first, startsWith('En la próxima parada'));
    expect(said.first, contains('tienes 2 entregas.'));
    expect(said.last, startsWith('Has llegado. En esta parada'));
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

  testWidgets('con paquetes pendientes en la parada no se abre; el último abre la siguiente',
      (tester) async {
    final (opener, _, store) = await _openRoute(tester);
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    expect(opener.opened, hasLength(1));

    await _openCurrentStop(tester);
    await _deliverCard(tester, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const Key('auto-navigate-strip')), findsNothing);
    expect(opener.opened, hasLength(1));

    await _deliverCard(tester, 2);
    expect(store.jobs.where((j) => j['stop'] == 'p-1')
        .every((j) => j['status'] == 'delivered'), isTrue);
    expect(find.byKey(const Key('auto-navigate-strip')), findsOneWidget);
    expect(find.textContaining('Siguiente'), findsWidgets);
    expect(opener.opened, hasLength(1));
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('auto-navigate-strip')), findsNothing);
    expect(opener.opened, hasLength(2));
    expect(opener.opened.last.toString(),
        'google.navigation:q=42.820200,-1.650200&mode=d');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('«Cancelar» evita la apertura y deja «Navegar»', (tester) async {
    final (opener, _, _) = await _openRoute(tester);
    await tester.tap(find.byKey(const Key('next-stop-navigate')));
    await tester.pumpAndSettle();
    await _openCurrentStop(tester);
    await _deliverCard(tester, 1);
    await _deliverCard(tester, 2);
    expect(find.byKey(const Key('auto-navigate-strip')), findsOneWidget);
    await tester.tap(find.byKey(const Key('auto-navigate-cancel')));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('auto-navigate-strip')), findsNothing);
    expect(opener.opened, hasLength(1));
    expect(find.descendant(of: find.byKey(const Key('next-stop-navigate')),
        matching: find.text('Continuar reparto')), findsOneWidget);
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
