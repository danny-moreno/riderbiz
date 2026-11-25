import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/capture_assignment_database.dart';
import 'package:riderbiz_mobile/features/capture_assignment/capture_assignment_store.dart';
import 'package:riderbiz_mobile/features/capture_assignment/capture_assignment_screens.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';
import 'package:riderbiz_mobile/real_label_probe_main.dart';

class _FailsFirstReadStore extends CaptureAssignmentStore {
  _FailsFirstReadStore({required super.database, required super.catalog});
  bool failZones = true;
  bool failParcels = true;
  @override
  Future<List<CaptureZoneDefinition>> zones() {
    if (failZones) {
      failZones = false;
      return Future.error(StateError('zones unavailable'));
    }
    return super.zones();
  }

  @override
  Future<List<CaptureParcel>> parcels(String loadId) {
    if (failParcels) {
      failParcels = false;
      return Future.error(StateError('parcels unavailable'));
    }
    return super.parcels(loadId);
  }
}

void main() {
  late CaptureAssignmentDatabase db;
  late CaptureAssignmentStore store;
  setUp(() {
    db = CaptureAssignmentDatabase.forTesting(NativeDatabase.memory());
    store = CaptureAssignmentStore(
      database: db,
      catalog: riderbizNavarraPostalCatalog,
    );
  });
  tearDown(() => db.close());

  testWidgets(
    'zone list retries a failed read without returning a Future from setState',
    (tester) async {
      final failing = _FailsFirstReadStore(
        database: db,
        catalog: riderbizNavarraPostalCatalog,
      );
      await tester.pumpWidget(
        MaterialApp(home: CaptureZonesScreen(store: failing)),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.text('No se pudieron cargar las zonas. Reintentar'),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Todavía no hay zonas configuradas.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'parcel list retries a failed read without returning a Future from setState',
    (tester) async {
      final failing = _FailsFirstReadStore(
        database: db,
        catalog: riderbizNavarraPostalCatalog,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: CaptureParcelsScreen(store: failing, loadId: 'load-test'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.text('No se pudieron cargar los paquetes. Reintentar'),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Todavía no hay paquetes asignados.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'first capture requires explicit zone setup and hides old camera controls',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: RealLabelOcrProbeScreen(assignmentStore: store)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Configurar zonas'), findsOneWidget);
      expect(find.textContaining('DHL preconfigurado'), findsNothing);
      expect(find.textContaining('Recorrido:'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );
  testWidgets(
    'zone editor commits selected locality and returns after saving',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: CaptureZonesScreen(store: store)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Crear zona'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'A');
      await tester.enterText(find.byType(TextField).at(1), '31610');
      await tester.pumpAndSettle();
      await tester.tap(find.text('31610 · Villava / Atarrabia'));
      await tester.tap(find.text('Guardar zona'));
      await tester.pumpAndSettle();
      expect(find.text('Zona A'), findsOneWidget);
      final zones = await store.zones();
      expect(zones, hasLength(1));
      expect(zones.single.placeKeys, contains('ES:31610:es-gdp-entidad-894'));
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('overlapping zone leaves the selection visible for correction', (
    tester,
  ) async {
    await store.saveZone(name: 'A', placeKeys: {'ES:31610:es-gdp-entidad-894'});
    await tester.pumpWidget(
      MaterialApp(home: CaptureZonesScreen(store: store)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear zona'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'B');
    await tester.enterText(find.byType(TextField).at(1), '31610');
    await tester.pumpAndSettle();
    await tester.tap(find.text('31610 · Villava / Atarrabia'));
    await tester.tap(find.text('Guardar zona'));
    await tester.pumpAndSettle();
    expect(
      find.text('Una localidad seleccionada ya pertenece a otra zona.'),
      findsOneWidget,
    );
    expect(find.text('Guardar zona'), findsOneWidget);
    expect(await store.zones(), hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });
}
