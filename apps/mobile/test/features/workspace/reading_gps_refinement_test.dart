import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart'
    show RiderBizDatabase;
import 'package:riderbiz_mobile/features/label_ocr/label_capture_layout.dart';
import 'package:riderbiz_mobile/features/label_ocr/riderbiz_motion.dart';
import 'package:riderbiz_mobile/features/route_optimization/accepted_route_store.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_port.dart';
import 'package:riderbiz_mobile/features/workspace/native_route_engine.dart';
import 'package:riderbiz_mobile/features/workspace/next_stop_sheet.dart';
import 'package:riderbiz_mobile/features/workspace/vehicle_editor.dart';
import 'package:riderbiz_mobile/features/workspace/workday_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_components.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/features/workspace/zone_load_card.dart';
import 'package:riderbiz_mobile/features/workspace/stop_position_screen.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';
import 'package:riderbiz_mobile/theme/riderbiz_palette.dart';

class _OfflineTiles extends TileProvider {
  static final Uint8List bytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgYGBgAAAABQABpfZFQAAAAABJRU5ErkJggg==',
  );
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(bytes);
}

class _ImmediateTestEngine extends NativeRouteEngine {
  _ImmediateTestEngine(RiderBizDatabase database) : super(database: database);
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
      explanation: const OptimizationExplanation(summary: 'Prueba de decisión'),
    );
  @override
  Future<List<RouteCoordinate>> geometry(
    List<Map<String, dynamic>> jobs,
    List<String> order,
    RouteCoordinate start,
  ) async => [
    start,
    const RouteCoordinate(latitude: 42.815, longitude: -1.643),
  ];
}

Widget _app(Widget screen, {bool dark = false, double scale = 1}) =>
    RepaintBoundary(
      key: const Key('refinement-render'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: riderBizTheme(
          brightness: dark ? Brightness.dark : Brightness.light,
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            padding: const EdgeInsets.only(top: 20, bottom: 24),
            viewPadding: const EdgeInsets.only(top: 20, bottom: 24),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: screen,
      ),
    );

Future<void> capture(WidgetTester tester, String name) async {
  const folder = String.fromEnvironment('VISUAL_REVIEW_DIR');
  if (folder.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('refinement-render')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(folder).create(recursive: true);
    await File('$folder/$name.png').writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  test('a reviewed address requires one exact entrance for routing', () {
    final row = {'country': 'ES', 'cp': '31610', 'locality': 'Villava', 'road': 'Calle Mayor',
        'house': '7', 'lat': 42.81, 'lon': -1.61};
    RouteCoordinate? resolve(List<dynamic> rows) =>
        matchReviewedStop('Calle Mayor, 7, 1d', '31610', 'Villava', 'ES', rows);
    expect(resolve([row, row])?.latitude, 42.81);
    // Without any portal position the map's street position is used.
    expect(resolve([{...row, 'house': ''}])?.latitude, 42.81);
    for (final difference in [{'cp': '31600'}, {'house': '17'},
        {'locality': 'Otra'}, {'road': 'Plaza Mayor'}]) {
      expect(resolve([{...row, ...difference}]), isNull);
    }
    expect(resolve([row, {...row, 'lat': 42.82}]), isNull);
  });

  test('address review saves text offline and only resolves pending parcels at that stop', () async {
    final store = WorkspaceStore(memoryOnly: true);
    addTearDown(store.dispose);
    await store.saveJobs([for (final id in [1, 2, 3])
      {'id': id, 'stop': id < 3 ? 'same' : 'other', 'status': 'pending'}]);
    await store.reviewStopAddress(store.workdayId, 'same',
        address: 'Calle Mayor 7', cp: '31610', locality: 'Villava');
    expect(store.jobs.first['coordinatesVerified'], isNot(true));
    expect(store.jobs.first['addressReviewed'], true);
    expect(needsStopTextReview(store.jobs.first), false);
    expect(needsStopTextReview({'address': 'Calle Mayor 7', 'cp': '31610', 'locality': 'Villava'}), false);
    expect(needsStopTextReview({...store.jobs.first, 'cp': '3161'}), true);
    Future<void> resolve(String address) => store.locateStopAddress(store.workdayId, 'same',
        address: address, cp: '31610', locality: 'Villava', country: 'ES', latitude: 42.81, longitude: -1.61);
    await resolve('Antigua 1');
    expect(store.jobs.first['coordinatesVerified'], isNot(true));
    await resolve('Calle Mayor 7');
    expect(store.jobs.take(2).every((job) => job['coordinatesVerified'] == true), true);
    expect(store.jobs.last.containsKey('lat'), false);
  });

  test('one stop, one position: every package of the portal is located whatever its spacing or floor', () async {
    final store = WorkspaceStore(memoryOnly: true);
    addTearDown(store.dispose);
    const stop = 'ADDRESS:ES:31610:P1:ULZAMA|23';
    await store.saveJobs([
      {'id': 1, 'stop': stop, 'status': 'pending', 'address': 'Calle Ulzama 23, 1D', 'cp': '31610', 'locality': 'Villava'},
      {'id': 2, 'stop': stop, 'status': 'pending', 'address': 'C. ULZAMA 23 2A', 'cp': '31610', 'locality': 'Villava / Atarrabia'},
    ]);
    await store.locateStopAddress(store.workdayId, stop, address: 'Calle Ulzama 23, 1D', cp: '31610',
        locality: 'Villava', country: 'ES', latitude: 42.83, longitude: -1.61);
    expect(store.jobs.every((j) => j['coordinatesVerified'] == true), isTrue);
  });

  testWidgets('review displays editable address text and returns the correction without a map', (tester) async {
    ReviewedStop? result;
    const channel = MethodChannel('riderbiz/stop-address');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var lookupCalls = 0;
    messenger.setMockMethodCallHandler(channel, (_) async { lookupCalls++; return []; });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => TextButton(
        onPressed: () async {
          result = await showDialog<ReviewedStop>(context: context,
              builder: (_) => const StopAddressDialog(address: 'Calle Mayor 1', cp: '31610',
                  locality: 'Villava', country: 'ES'));
        }, child: const Text('Revisar')))));
    await tester.tap(find.text('Revisar'));
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsNothing);
    await tester.enterText(find.byType(TextFormField).first, 'Calle Mayor 7');
    await tester.tap(find.text('Confirmar dirección'));
    await tester.pumpAndSettle();
    expect(result?.address, 'Calle Mayor 7');
    expect(lookupCalls, 0);
  });

  testWidgets('large text and a keyboard leave the full address form reachable on a small screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(() { tester.view.resetPhysicalSize(); tester.view.resetDevicePixelRatio(); });
    await tester.pumpWidget(MaterialApp(home: MediaQuery(
      data: const MediaQueryData(size: Size(320, 568), textScaler: TextScaler.linear(1.8),
          viewInsets: EdgeInsets.only(bottom: 215)),
      child: const StopAddressDialog(address: 'Calle con un nombre largo, 7, primero derecha',
          cp: '31610', locality: 'Villava', country: 'ES'))));
    expect(find.text('Calle y número'), findsOneWidget);
    await tester.ensureVisible(find.text('Confirmar dirección'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmar dirección').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  setUpAll(() async {
    final font = FontLoader('Poppins');
    for (final name in [
      'Poppins-Regular.ttf',
      'Poppins-SemiBold.ttf',
      'Poppins-Bold.ttf',
    ]) {
      font.addFont(rootBundle.load('assets/fonts/$name'));
    }
    await font.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  testWidgets(
    'reading is quiet until confirmed; confirmations are green and duplicates red',
    (tester) async {
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: LabelCaptureLayout(
              preview: const ColoredBox(color: Colors.black),
              count: 0,
              onFinish: () {},
            ),
          ),
        ),
      );
      expect(find.textContaining('BUSCANDO'), findsNothing);
      expect(
        find.byKey(const ValueKey('label-animated-feedback')),
        findsNothing,
      );
      await tester.pumpWidget(
        _app(
          const Scaffold(
            body: AnimatedReadingFeedback(
              reference: 'one',
              successTitle: 'Leído',
              successSubtitle: 'Siguiente paquete',
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      var box =
          tester
                  .widget<DecoratedBox>(
                    find.byKey(const ValueKey('label-animated-feedback')),
                  )
                  .decoration
              as BoxDecoration;
      expect(box.gradient, isA<LinearGradient>());
      final successColors = (box.gradient! as LinearGradient).colors;
      expect(successColors.first, RiderBizColors.light.delivered);
      expect(successColors.last, isNot(successColors.first));
      for (final color in successColors) {
        expect(color.a, 1);
        final a = color.computeLuminance();
        final b = RiderBizPalette.cloud.computeLuminance();
        expect(
          (math.max(a, b) + .05) / (math.min(a, b) + .05),
          greaterThanOrEqualTo(4.5),
        );
      }
      expect(find.text('Leído'), findsOneWidget);
      await tester.pumpWidget(
        _app(
          const Scaffold(
            body: AnimatedReadingFeedback(
              reference: 'repeat-one',
              repeated: true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      box =
          tester
                  .widget<DecoratedBox>(
                    find.byKey(const ValueKey('label-animated-feedback')),
                  )
                  .decoration
              as BoxDecoration;
      expect(box.gradient, isA<LinearGradient>());
      final repeatedColors = (box.gradient! as LinearGradient).colors;
      expect(repeatedColors.first, RiderBizMotion.error);
      expect(repeatedColors.last, isNot(repeatedColors.first));
      for (final color in repeatedColors) {
        expect(color.a, 1);
        final a = color.computeLuminance();
        final b = RiderBizMotion.cloud.computeLuminance();
        expect(
          (math.max(a, b) + .05) / (math.min(a, b) + .05),
          greaterThanOrEqualTo(4.5),
        );
      }
      expect(find.text('Paquete ya leído'), findsOneWidget);
      expect(find.text('Siguiente paquete'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final size in [
    const Size(320, 568),
    const Size(390, 780),
    const Size(844, 390),
  ]) {
    for (final dark in [false, true]) {
      testWidgets(
        'lowered sheet keeps next parcel, operation and zone visible at $size dark=$dark',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          var opened = false;
          final jobs = [
            for (var i = 0; i < 3; i++) {'kind': 'delivery', 'zone': 'A1', 'address': 'Calle Mayor, 12'},
          ];
          await tester.pumpWidget(
            _app(
              Scaffold(
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: Colors.grey),
                    const Positioned(
                      top: 40,
                      right: 16,
                      child: Icon(
                        Icons.my_location,
                        key: Key('centering-control'),
                      ),
                    ),
                    NextStopSheet(
                      jobs: jobs,
                      onDetails: () => opened = true,
                      children: [
                        for (var i = 0; i < 15; i++)
                          ListTile(title: Text('Parada $i')),
                      ],
                    ),
                  ],
                ),
              ),
              dark: dark,
              scale: 1.3,
            ),
          );
          await tester.pumpAndSettle();
          await tester.drag(
            find.byKey(const Key('next-stop-drag-handle')),
            const Offset(0, 700),
          );
          await tester.pumpAndSettle();
          expect(find.text('Siguiente paquete'), findsOneWidget);
          expect(find.text('Calle Mayor, 12'), findsOneWidget);
          expect(find.text('Entrega · 3 paquetes'), findsOneWidget);
          expect(find.text('Zona'), findsOneWidget);
          final informationTap = find.byKey(const Key('next-stop-open-packages'));
          expect(informationTap.hitTestable(), findsOneWidget);
          expect(find.text('Ver paquetes'), findsNothing);
          await tester.tap(informationTap);
          expect(opened, isTrue);
          final information = tester.getRect(
            find.byKey(const Key('next-stop-information')),
          );
          final zone = tester.getRect(
            find.byKey(const ValueKey('next-stop-zone-0')),
          );
          expect(zone.left, greaterThan(information.right));
          expect(zone.bottom, lessThanOrEqualTo(size.height - 24));
          expect(information.bottom, lessThanOrEqualTo(size.height - 24));
          await capture(tester, 'gps-collapsed-${size.width.toInt()}-$dark');
          await tester.tap(find.byTooltip('Información de los paquetes'));
          expect(opened, isTrue);
          opened = false;
          await tester.drag(
            find.byKey(const Key('next-stop-drag-handle')),
            const Offset(0, -450),
          );
          await tester.pumpAndSettle();
          final surface = tester.getRect(
            find.byKey(const Key('next-stop-sheet-surface')),
          );
          expect(
            surface.top,
            greaterThan(
              tester.getRect(find.byKey(const Key('centering-control'))).bottom,
            ),
          );
          expect(opened, isFalse);
          await tester.drag(find.byKey(const Key('next-stop-pending-list')),
              const Offset(0, -160));
          await tester.pumpAndSettle();
          final background =
              tester
                      .widget<DecoratedBox>(
                        find.byKey(const Key('next-stop-sheet-surface')),
                      )
                      .decoration
                  as BoxDecoration;
          for (final stop in (background.gradient! as LinearGradient).colors) {
            expect(stop.a, closeTo(.7, .01));
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets('mixed stop reports both operations and every actual zone', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: NextStopSummary(
            jobs: const [
              {'kind': 'delivery', 'zone': 'A1', 'address': 'Calle Mayor, 12'},
              {'kind': 'pickup', 'zone': 'B2'},
            ],
            onDetails: () {},
          ),
        ),
      ),
    );
    expect(find.text('Entrega y recogida · 2 paquetes'), findsOneWidget);
    expect(find.text('A1'), findsOneWidget);
    expect(find.text('B2'), findsOneWidget);
    expect(find.text('Zonas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'simulation optimization stays visible then opens the real GPS widget',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 780);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = WorkspaceStore(memoryOnly: true);
      await store.replaceWorkload(fiftyPackageFixture(), 'SIM-TRANSITION');
      final repartoChanges = <bool>[];
      await tester.pumpWidget(
        _app(
          WorkdayScreen(
            store: store,
            database: db,
            engine: _ImmediateTestEngine(db),
            simulation: true,
            onRepartoChanged: repartoChanges.add,
            mapTileProvider: _OfflineTiles(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(MediaQuery.sizeOf(tester.element(find.byType(WorkdayScreen))),
        const Size(390, 780));
      final finish = find.text('Preparar ruta');
      await tester.ensureVisible(finish);
      await tester.pumpAndSettle();
      await tester.tap(finish);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Estoy optimizando tu ruta'), findsOneWidget);
      expect(find.text('¿Listo para ganar dinero hoy?'), findsOneWidget);
      expect(find.byType(FlutterMap), findsNothing);
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pumpAndSettle();
      expect(find.text('¿Deseas optimizar?'), findsOneWidget);
      expect(find.byType(FlutterMap), findsNothing);
      await tester.tap(find.byKey(const Key('route-accept-optimization')));
      await tester.pumpAndSettle();
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(repartoChanges, [true]);
      expect(find.byTooltip('Centrar'), findsOneWidget);
      expect(find.text('Entrega y recogida · 3 paquetes'), findsAtLeastNWidgets(1));
      expect(store.jobs, hasLength(50));
      expect(store.jobs.every((j) => j['status'] == 'pending'), isTrue);
      final progressSemantics = tester.getSemantics(
        find.byKey(const Key('reparto-progress')),
      ).getSemanticsData();
      expect(double.tryParse(progressSemantics.value), 0);
      expect(progressSemantics.label, contains('0 de 20 paradas resueltas'));
      final savedJobs = jsonEncode(store.jobs);
      final map = tester.getRect(find.byKey(const Key('reparto-map')));
      final header = tester.getRect(find.byKey(const Key('reparto-compact-header')));
      final collapsed = tester.getRect(find.byKey(const Key('next-stop-sheet-surface')));
      expect(map.top, greaterThanOrEqualTo(header.bottom));
      final headerWidget = tester.widget<AppBar>(
        find.byKey(const Key('reparto-compact-header')),
      );
      expect(headerWidget.centerTitle, isTrue);
      expect(headerWidget.toolbarHeight, 56);
      expect(collapsed.top - header.bottom, greaterThan(map.height * .5));
      expect(find.text('Ver paquetes'), findsNothing);
      final open = find.byKey(const Key('next-stop-open-packages'));
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.text('Gestionar'), findsNothing);
      final parcel = find.byKey(const ValueKey('parcel-actions-1'));
      await tester.ensureVisible(parcel);
      // One package, or one card for a floor (Danny, 05-12-2026).
      expect(find.descendant(of: parcel, matching: find.textContaining(RegExp(r'^Entregados?$'))), findsOneWidget);
      final close = find.byKey(const Key('parcel-details-close'));
      expect(close.hitTestable(), findsOneWidget);
      final closeBounds = tester.getRect(close);
      await tester.drag(find.byKey(const Key('parcel-details-list')),
          const Offset(0, -250));
      await tester.pumpAndSettle();
      expect(close.hitTestable(), findsOneWidget);
      expect(tester.getRect(close), closeBounds);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.byType(ParcelDetailsSheet), findsNothing);
      expect(jsonEncode(store.jobs), savedJobs);
      await tester.drag(find.byKey(const Key('next-stop-drag-handle')),
          const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.text('Entregas y recogidas pendientes').hitTestable(), findsOneWidget);
      final nextPending = find.byKey(const ValueKey('reparto-pending-stop-1-0'));
      await tester.ensureVisible(nextPending);
      await tester.pumpAndSettle();
      await tester.tap(nextPending);
      await tester.pumpAndSettle();
      expect(find.byType(ParcelDetailsSheet), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ParcelDetailsSheet), findsNothing);
      expect(jsonEncode(store.jobs), savedJobs);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('parcel details close from the thumb area and by downward drag above persistent tabs',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(Scaffold(
        bottomNavigationBar: const SizedBox(
          key: Key('persistent-test-tabs'), height: 64,
          child: Center(child: Text('Inicio · Jornada · Reparto · Equipo · Más')),
        ),
        body: Navigator(
          key: navigator,
          onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (context) => Scaffold(
            body: Center(child: FilledButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context, isScrollControlled: true, showDragHandle: true,
                builder: (sheetContext) => ParcelDetailsSheet(
                  onClose: () => Navigator.pop(sheetContext),
                  children: [for (var i = 0; i < 25; i++) ListTile(title: Text('Paquete $i'))],
                ),
              ),
              child: const Text('Abrir paquetes de prueba'),
            )),
          )),
        ),
      )));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abrir paquetes de prueba'));
      await tester.pumpAndSettle();
      final tabs = find.byKey(const Key('persistent-test-tabs'));
      expect(tabs.hitTestable(), findsOneWidget);
      final close = find.byKey(const Key('parcel-details-close'));
      expect(tester.getRect(close).bottom, lessThanOrEqualTo(tester.getRect(tabs).top));
      await tester.drag(find.byKey(const Key('parcel-details-list')), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(close.hitTestable(), findsOneWidget);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.byType(ParcelDetailsSheet), findsNothing);
      await tester.tap(find.text('Abrir paquetes de prueba'));
      await tester.pumpAndSettle();
      final sheet = tester.getRect(find.byType(BottomSheet));
      await tester.flingFrom(Offset(sheet.center.dx, sheet.top + 14),
          const Offset(0, 550), 1600);
      await tester.pumpAndSettle();
      expect(find.byType(ParcelDetailsSheet), findsNothing);
      expect(tabs.hitTestable(), findsOneWidget);
      expect(navigator.currentState!.canPop(), isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'leaving during the visible transition cancels its timer cleanly',
    (tester) async {
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = WorkspaceStore(memoryOnly: true);
      await store.replaceWorkload(fiftyPackageFixture(), 'SIM-EXIT');
      await tester.pumpWidget(
        _app(
          WorkdayScreen(
            store: store,
            database: db,
            engine: _ImmediateTestEngine(db),
            simulation: true,
            mapTileProvider: _OfflineTiles(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final finish = find.text('Preparar ruta');
      await tester.ensureVisible(finish);
      await tester.pumpAndSettle();
      await tester.tap(finish);
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'load zones show saved backgrounds and quantities outside preparation',
    (tester) async {
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = WorkspaceStore(memoryOnly: true);
      await store.replaceWorkload(fiftyPackageFixture(), 'COLOR-LOAD');
      store.zones = [
        {'label': 'A1', 'color': 0xFF455A90},
        {'label': 'B2', 'color': 0xFFB9F227},
      ];
      await tester.pumpWidget(
        _app(
          WorkdayScreen(
            store: store,
            database: db,
            engine: _ImmediateTestEngine(db),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ZoneLoadCard), findsNothing);
      final zones = find.widgetWithText(OutlinedButton, 'Zonas de carga');
      await tester.scrollUntilVisible(zones, 250);
      await tester.pumpAndSettle();
      expect(zones.hitTestable(), findsOneWidget);
      await tester.tap(zones.hitTestable());
      await tester.pumpAndSettle();

      final vehicle = find.byType(VehicleEditor);
      expect(vehicle, findsOneWidget);
      expect(tester.widget<VehicleEditor>(vehicle).showLoad, isTrue);
      final vehicleScroll = find.descendant(
        of: vehicle,
        matching: find.byType(Scrollable),
      );
      final heading = find.descendant(
        of: vehicle,
        matching: find.text('Paquetes por zona'),
      );
      await tester.scrollUntilVisible(heading, 250, scrollable: vehicleScroll);
      await tester.pumpAndSettle();
      expect(heading.hitTestable(), findsOneWidget);
      for (final entry in {
        'A1': 0xFF455A90,
        'B2': 0xFFB9F227,
        'C3': 0xFF9AB5D9,
        'D4': 0xFFE7AE82,
      }.entries) {
        final card = find.descendant(
          of: vehicle,
          matching: find.byKey(ValueKey('load-zone-${entry.key}')),
        );
        await tester.scrollUntilVisible(card, 250, scrollable: vehicleScroll);
        await tester.pumpAndSettle();
        final decoration =
            tester.widget<Container>(card).decoration as BoxDecoration;
        expect(
          (decoration.gradient! as LinearGradient).colors.first,
          Color(entry.value),
        );
        expect(
          find.descendant(
            of: card,
            matching: find.text(
              '${entry.key == 'A1' || entry.key == 'B2' ? 13 : 12} paquetes previstos',
            ),
          ),
          findsOneWidget,
        );
      }
      expect(store.jobs, hasLength(50));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'zone cards retain the user color in both themes and use consistent defaults',
    (tester) async {
      const chosen = Color(0xFF455A90);
      final zones = <Map<String, dynamic>>[
        {'label': 'A1', 'name': 'Centro', 'color': chosen.toARGB32()},
      ];
      expect(loadZoneColor(zones, 'A1', 0), chosen);
      expect(loadZoneColor(zones, 'Centro', 0), chosen);
      expect(loadZoneColor(zones, 'B2', 1), rbVolt);
      for (final dark in [false, true]) {
        await tester.pumpWidget(
          _app(
            const Scaffold(
              body: ZoneLoadCard(label: 'A1', count: 13, color: chosen),
            ),
            dark: dark,
          ),
        );
        final card =
            tester
                    .widget<Container>(
                      find.byKey(const ValueKey('load-zone-A1')),
                    )
                    .decoration
                as BoxDecoration;
        expect((card.gradient! as LinearGradient).colors.first, chosen);
        await capture(tester, 'zone-selected-color-$dark');
        final text = tester
            .widget<Text>(find.text('13 paquetes previstos'))
            .style!
            .color!;
        final a = text.computeLuminance(), b = chosen.computeLuminance();
        expect(
          (math.max(a, b) + .05) / (math.min(a, b) + .05),
          greaterThanOrEqualTo(4.5),
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
}
