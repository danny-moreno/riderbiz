import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/dashboard/dashboard_screen.dart';
import 'package:riderbiz_mobile/features/operator_settings/add_operator_service.dart';
import 'package:riderbiz_mobile/features/workspace/vehicle_editor.dart';
import 'package:riderbiz_mobile/features/workspace/work_area_map_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

// Danny, 30/11/2026: the map of zones opens from the home and from
// «Agregar zona» in «Personalizar zona».
void main() {
  testWidgets('«Personalizar zona»: a new zone takes its municipalities from the map', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    String? saved;
    final store = WorkspaceStore(readData: () async => saved, writeData: (v) async => saved = v);
    addTearDown(store.dispose);
    await store.saveSetup({'completed': true, 'role': 'owner'});
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(), home: Builder(builder: (context) => Scaffold(
      body: Center(child: FilledButton(
        onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => VehicleEditor(store: store))),
        child: const Text('Abrir furgoneta'),
      )),
    ))));
    await tester.tap(find.text('Abrir furgoneta'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('customize-vehicle-layout')));
    await tester.pumpAndSettle();
    final add = find.byKey(const Key('add-vehicle-zone'));
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    final button = find.byKey(const Key('zone-areas-map'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(button, findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(button);
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 800));
    });
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(WorkAreaMapScreen), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('work-area-map'))));
    await tester.pump();
    expect(find.textContaining(': en la zona'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('work-area-map-confirm')));
    await tester.pumpAndSettle();
    expect(find.byType(WorkAreaMapScreen), findsNothing);
    final save = find.byKey(const Key('save-vehicle-layout'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(save);
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.text('Abrir furgoneta'), findsOneWidget, reason: 'the layout was saved and closed');
    final areas = (store.setup['areas'] as List).cast<Map>();
    expect(areas, hasLength(1));
    expect(areas.single['id'], startsWith('municipality:31'));
    expect(areas.single['kind'], 'municipality');
    expect(store.zones.single['areaIds'], [areas.single['id']]);
  });

  testWidgets('a municipality of another zone is not taken twice', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final doc = jsonDecode(File('assets/geo/navarra_zones.json').readAsStringSync()) as Map<String, dynamic>;
    final all = {
      for (final m in (doc['municipalities'] as List).cast<Map<String, dynamic>>())
        'municipality:31${(m['id'] as num).toInt().toString().padLeft(3, '0')}': 'B2',
    };
    WorkAreaMapResult? result;
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(), home: Builder(builder: (context) => Scaffold(
      body: Center(child: FilledButton(
        onPressed: () async => result = await Navigator.push<WorkAreaMapResult>(context, MaterialPageRoute(
            builder: (_) => WorkAreaMapScreen(zoneLabel: 'A1', areaIds: const ['31201:b:beloso'], takenBy: all))),
        child: const Text('Abrir'),
      )),
    ))));
    await tester.runAsync(() async {
      await tester.tap(find.text('Abrir'));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 800));
    });
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('work-area-map'))));
    await tester.pump();
    expect(find.textContaining('ya está en la zona B2'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('work-area-map-confirm')));
    await tester.pumpAndSettle();
    expect(find.byType(WorkAreaMapScreen), findsNothing);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    // Areas that are not municipalities stay in the zone.
    expect(result!.areaIds, ['31201:b:beloso']);
    expect(result!.areas, isEmpty);
  });

  // Danny, 05/12/2026: «Personalizar zonas» uses the same map as «Zona de
  // reparto»: zoomed in, a postcode area is taken on its own.
  testWidgets('zoomed in, a load zone takes a postcode area', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    WorkAreaMapResult? result;
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(), home: Builder(builder: (context) => Scaffold(
      body: Center(child: FilledButton(
        onPressed: () async => result = await Navigator.push<WorkAreaMapResult>(context, MaterialPageRoute(
            builder: (_) => const WorkAreaMapScreen(zoneLabel: 'A1', areaIds: [], takenBy: {}))),
        child: const Text('Abrir'),
      )),
    ))));
    await tester.runAsync(() async {
      await tester.tap(find.text('Abrir'));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 800));
    });
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    final center = tester.getCenter(find.byKey(const ValueKey('work-area-map')));
    // Pinch out about x8 around the centre of the map.
    final a = await tester.startGesture(center - const Offset(20, 0), pointer: 1);
    final b = await tester.startGesture(center + const Offset(20, 0), pointer: 2);
    for (var i = 1; i <= 28; i++) {
      await a.moveTo(center - Offset(20 + 5.0 * i, 0));
      await b.moveTo(center + Offset(20 + 5.0 * i, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await a.up();
    await b.up();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(center);
    await tester.pump();
    final line = tester.widget<Text>(find.byKey(const ValueKey('work-area-map-message'))).data!;
    expect(line, matches(RegExp(r'^31\d{3} · .+: en la zona A1\.$')), reason: line);
    await tester.tap(find.byKey(const ValueKey('work-area-map-confirm')));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    expect(result!.areaIds.single, startsWith('postcode:31'));
    final area = result!.areas.single;
    expect(area['kind'], 'postcodeArea');
    expect(area['placeKeys'], isNotEmpty);
  });

  testWidgets('home: «Zona de reparto» asks for an operator first', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final store = WorkspaceStore(memoryOnly: true);
    addTearDown(store.dispose);
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(),
        home: DashboardScreen(database: database, store: store, validationBuilder: (_) => const SizedBox())));
    await tester.pumpAndSettle();
    final block = find.byKey(const Key('module-zones'));
    await tester.scrollUntilVisible(block, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(block);
    await tester.pumpAndSettle();
    expect(find.text('Añade primero un operador en Operadores y tarifas.'), findsOneWidget);

    final now = DateTime(2026, 11, 30, 9);
    for (final (i, name) in ['GLS', 'SEUR'].indexed) {
      await AddOperatorService(database).save(AddOperatorRequest(
        id: 'PREP-$i', name: name, at: now, duration: OperatorDuration.today, days: 1,
        deliveryMinor: 120, pickupMinor: 150));
    }
    await tester.tap(block);
    await tester.pumpAndSettle();
    expect(find.text('Zona de reparto de…'), findsOneWidget);
    expect(find.text('GLS'), findsOneWidget);
    expect(find.text('SEUR'), findsOneWidget);
    expect(shortcutLabels['zones'], 'Zona de reparto');
  });
}
