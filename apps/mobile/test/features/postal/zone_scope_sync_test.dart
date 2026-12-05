import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/postal_configuration_database.dart';
import 'package:riderbiz_mobile/features/postal/postal_configuration_store.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';
import 'package:riderbiz_mobile/features/postal/postal_route_context.dart';
import 'package:riderbiz_mobile/features/postal/zone_scope_sync.dart';
import 'package:riderbiz_mobile/features/workspace/vehicle_editor.dart';
import 'package:riderbiz_mobile/features/workspace/work_area_map_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

// Cambio 1 (Danny, 04-12-2026): al guardar las zonas de carga, sus
// localidades pasan solas al lector. Solo metadatos: ids del catálogo.
PostalConfigurationStore store(PostalConfigurationDatabase db) => PostalConfigurationStore(
      database: db,
      reference: riderbizNavarraPostalCatalog,
      metadata: navarraPostalMetadata,
    );
const villavaId = 'es-gdp-entidad-894', burladaId = 'es-gdp-entidad-227';
final villavaArea = workAreaForMunicipality('31258', 'Villava/Atarrabia', ['31610']);
final burladaArea = workAreaForMunicipality('31060', 'Burlada/Burlata', ['31600']);

void main() {
  test('areas map to the same place ids as «Localidades del recorrido»', () {
    final ids = readerPlaceIdsForAreas(riderbizNavarraPostalCatalog, [villavaArea, burladaArea]);
    expect(ids, containsAll([villavaId, burladaId]));
    expect(riderbizNavarraPostalCatalog.placeIds.containsAll(ids), isTrue);
    expect(readerPlaceIdsForAreas(riderbizNavarraPostalCatalog, [
      {'id': 'x', 'name': 'Fuera', 'cps': ['28001']},
    ]), isEmpty);
  });

  group('with the phone database', () {
    late PostalConfigurationDatabase db;
    setUp(() => db = PostalConfigurationDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() async => db.close());

    test('the union never removes a saved locality', () async {
      await store(db).loadOrCreate(initial: PostalRouteContext(countryCode: 'ES', placeIds: {villavaId}));
      final added = await syncZoneAreasToReaderScope([burladaArea], database: db);
      final saved = (await store(db).loadOrCreate()).placeIds;
      expect(saved, containsAll([villavaId, burladaId]));
      expect(added, saved.length - 1);
      expect(readerScopeMessage(added), '$added ${added == 1 ? 'localidad añadida' : 'localidades añadidas'} al lector');
    });

    test('«Todas las localidades» is not modified', () async {
      await store(db).loadOrCreate(initial: PostalRouteContext(countryCode: 'ES'));
      expect(await syncZoneAreasToReaderScope([villavaArea, burladaArea], database: db), 0);
      expect((await store(db).loadOrCreate()).placeIds, isEmpty);
    });

    test('without changes there is no message', () async {
      await store(db).loadOrCreate(initial: PostalRouteContext(countryCode: 'ES', placeIds: {villavaId}));
      await syncZoneAreasToReaderScope([villavaArea], database: db);
      final before = (await store(db).loadOrCreate()).toJson();
      final added = await syncZoneAreasToReaderScope([villavaArea], database: db);
      expect(added, 0);
      expect(readerScopeMessage(added), isNull);
      expect((await store(db).loadOrCreate()).toJson(), before);
    });
  });

  test('reopening the app keeps the scope', () async {
    final dir = await Directory.systemTemp.createTemp('rb_scope');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/postal.sqlite');
    var db = PostalConfigurationDatabase.forTesting(NativeDatabase(file));
    await store(db).loadOrCreate(initial: PostalRouteContext(countryCode: 'ES', placeIds: {villavaId}));
    await syncZoneAreasToReaderScope([burladaArea], database: db);
    await db.close();
    db = PostalConfigurationDatabase.forTesting(NativeDatabase(file));
    addTearDown(db.close);
    expect((await store(db).loadOrCreate()).placeIds, containsAll([villavaId, burladaId]));
  });

  Future<void> saveLayout(WidgetTester tester, int added) async {
    await tester.binding.setSurfaceSize(const Size(400, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    String? saved;
    final ws = WorkspaceStore(readData: () async => saved, writeData: (v) async => saved = v);
    addTearDown(ws.dispose);
    await ws.saveSetup({'completed': true, 'role': 'owner', 'areas': [villavaArea]});
    await ws.saveVehicleLayout(proposedZones([villavaArea]), const {});
    final synced = <List<Map<String, dynamic>>>[];
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(), home: Builder(builder: (context) => Scaffold(
      body: Center(child: FilledButton(
        onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => VehicleEditor(
          store: ws,
          syncReaderScope: (areas) async {
            synced.add(areas);
            return added;
          },
        ))),
        child: const Text('Abrir furgoneta'),
      )),
    ))));
    await tester.tap(find.text('Abrir furgoneta'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('customize-vehicle-layout')));
    await tester.pumpAndSettle();
    final save = find.byKey(const Key('save-vehicle-layout'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(save);
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.text('Abrir furgoneta'), findsOneWidget);
    expect(synced.single.map((a) => a['id']), [villavaArea['id']]);
  }

  testWidgets('«Guardar distribución» shows one line when localities were added', (tester) async {
    await saveLayout(tester, 3);
    expect(find.text('3 localidades añadidas al lector'), findsOneWidget);
  });

  testWidgets('«Guardar distribución» shows nothing when nothing was added', (tester) async {
    await saveLayout(tester, 0);
    expect(find.byType(SnackBar), findsNothing);
  });
}
