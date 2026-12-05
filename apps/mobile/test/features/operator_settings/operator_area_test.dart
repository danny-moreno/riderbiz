import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/capture_assignment_database.dart';
import 'package:riderbiz_mobile/features/capture_assignment/capture_assignment_store.dart';
import 'package:riderbiz_mobile/features/operator_settings/operator_area_screen.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';

// Danny, 27/11/2026: each operator has its delivery area; it starts as the
// rider's usual area and a new locality gets a load zone at once.
void main() {
  late CaptureAssignmentDatabase db;
  late CaptureAssignmentStore store;
  setUp(() async {
    db = CaptureAssignmentDatabase.forTesting(NativeDatabase.memory());
    store = CaptureAssignmentStore(database: db, catalog: riderbizNavarraPostalCatalog);
    final burlada = riderbizNavarraPostalCatalog.lookup('ES', '31600').first;
    await store.saveZone(name: 'A', placeKeys: {capturePlaceKey(burlada)});
  });
  tearDown(() => db.close());

  test('no area set: the usual area; a saved area replaces it', () async {
    expect(await store.operatorArea('GLS'), await store.usualArea());
    final villava = capturePlaceKey(riderbizNavarraPostalCatalog.lookup('ES', '31610').first);
    await store.saveOperatorArea('G L S', {villava});
    expect(await store.operatorArea('gls'), {villava});
  });

  testWidgets('confirming keeps the usual area; a new postcode needs a load zone', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: OperatorAreaScreen(operatorName: 'GLS', store: store)));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    });
    // The list, the postcode and the load zones open in a window over the map.
    expect(find.byKey(const ValueKey('area-postcode')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('area-details')));
    await tester.pumpAndSettle();
    final details = find.descendant(of: find.byKey(const ValueKey('area-details-list')), matching: find.byType(Scrollable));
    await tester.scrollUntilVisible(find.byKey(const ValueKey('area-postcode')), 200, scrollable: details.first);
    expect(find.textContaining('31600', skipOffstage: false), findsWidgets);
    await tester.enterText(find.byKey(const ValueKey('area-postcode')), '31610');
    await tester.tap(find.byKey(const ValueKey('area-add')));
    await tester.pump();
    expect(find.text('Elige su zona de carga', skipOffstage: false), findsWidgets);
    await tester.scrollUntilVisible(find.text('Volver al mapa'), 200, scrollable: details.first);
    await tester.tap(find.text('Volver al mapa'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 sin zona'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('area-confirm')));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    });
    await tester.pumpAndSettle();
    // The error is said and the window opens again at the missing zones.
    expect(find.text('Asigna una zona de carga a las localidades nuevas.', skipOffstage: false), findsWidgets);
    expect(find.byKey(const ValueKey('area-details-list')), findsOneWidget);
  });

  // 30/11/2026: the map is not inside the scrolling list (the list took the
  // pinch and the map looked blocked) and a tap says what it marked.
  testWidgets('the map zooms outside the list and a tap marks one municipality', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: OperatorAreaScreen(operatorName: 'GLS', store: store)));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    final map = find.byKey(const ValueKey('zone-map'));
    expect(map, findsOneWidget);
    expect(find.ancestor(of: map, matching: find.byType(Scrollable)), findsNothing);
    expect(find.byKey(const ValueKey('area-confirm')).hitTestable(), findsOneWidget);
    // The map takes most of the screen.
    expect(tester.getSize(map).height, greaterThan(800 * .55));
    // Pinch: two fingers apart, the map zooms.
    final center = tester.getCenter(map);
    final a = await tester.startGesture(center - const Offset(10, 0), pointer: 1);
    final b = await tester.startGesture(center + const Offset(10, 0), pointer: 2);
    for (var i = 1; i <= 10; i++) {
      await a.moveTo(center - Offset(10.0 + 8 * i, 0));
      await b.moveTo(center + Offset(10.0 + 8 * i, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await a.up();
    await b.up();
    await tester.pump();
    final iv = tester.widget<InteractiveViewer>(map);
    expect(iv.transformationController!.value.getMaxScaleOnAxis(), greaterThan(2));
    expect(find.byKey(const ValueKey('zone-map-reset')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('zone-map-reset')));
    await tester.pump();
    expect(iv.transformationController!.value.getMaxScaleOnAxis(), closeTo(1, 1e-6));
    // A tap marks or unmarks the tapped area and says so.
    await tester.tapAt(center);
    await tester.pump();
    expect(find.textContaining('marcado'), findsOneWidget);
  });
}
