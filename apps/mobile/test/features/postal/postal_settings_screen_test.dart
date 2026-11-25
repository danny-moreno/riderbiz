import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/postal_configuration_database.dart';
import 'package:riderbiz_mobile/features/postal/persistent_postal_scope.dart';
import 'package:riderbiz_mobile/features/postal/postal_configuration_store.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';
import 'package:riderbiz_mobile/features/postal/postal_route_context.dart';
import 'package:riderbiz_mobile/features/postal/postal_route_editor.dart';

Future<void> openEditor(
  WidgetTester tester, {
  required Future<void> Function(PostalRouteContext) save,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push<PostalRouteContext>(
              MaterialPageRoute<PostalRouteContext>(
                builder: (_) => PostalRouteEditor(
                  catalog: riderbizNavarraPostalCatalog,
                  initial: PostalRouteContext(
                    countryCode: 'ES',
                    placeIds: {'es-gdp-entidad-894'},
                  ),
                  persist: save,
                ),
              ),
            ),
            child: const Text('Abrir configuración'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir configuración'));
  await tester.pumpAndSettle();
}

Future<void> waitForPostalLoad(WidgetTester tester) async {
  for (var attempt = 0; attempt < 500; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) return;
  }
  fail('Postal loading did not finish.');
}

void main() {
  testWidgets('saving waits for commit before leaving and freezes editing', (
    tester,
  ) async {
    final committed = Completer<void>();
    PostalRouteContext? captured;
    await openEditor(
      tester,
      save: (chosen) {
        captured = chosen;
        return committed.future;
      },
    );
    await tester.tap(find.text('Guardar localidades'));
    await tester.pump();
    expect(captured!.placeIds, {'es-gdp-entidad-894'});
    expect(find.text('Guardando…'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(PostalRouteEditor), findsOneWidget);
    committed.complete();
    await tester.pumpAndSettle();
    expect(find.byType(PostalRouteEditor), findsNothing);
    expect(find.text('Abrir configuración'), findsOneWidget);
  });

  testWidgets('save error keeps editor and chosen draft; retry can commit', (
    tester,
  ) async {
    var attempts = 0;
    await openEditor(
      tester,
      save: (_) async {
        if (++attempts == 1) throw StateError('test');
      },
    );
    await tester.tap(find.text('Guardar localidades'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('La selección anterior sigue activa'),
      findsOneWidget,
    );
    expect(find.text('1 referencias seleccionadas'), findsOneWidget);
    await tester.tap(find.text('Guardar localidades'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.byType(PostalRouteEditor), findsNothing);
  });

  testWidgets(
    'phone settings are recovered by the OCR gate before building its child',
    (tester) async {
      final db = PostalConfigurationDatabase.forTesting(
        NativeDatabase.memory(),
      );
      addTearDown(db.close);
      final store = PostalConfigurationStore(
        database: db,
        reference: riderbizNavarraPostalCatalog,
        metadata: navarraPostalMetadata,
      );
      await tester.runAsync(
        () => store.loadOrCreate(
          initial: PostalRouteContext(
            countryCode: 'ES',
            placeIds: {'es-gdp-entidad-894'},
          ),
        ),
      );
      PostalRouteContext? profile;
      await tester.pumpWidget(
        MaterialApp(
          home: PersistentPostalScope(
            database: db,
            builder: (context, catalog, chosen, save) {
              profile = chosen;
              return const Scaffold(body: Text('OCR listo'));
            },
          ),
        ),
      );
      expect(find.text('OCR listo'), findsNothing);
      await waitForPostalLoad(tester);
      await tester.pumpAndSettle();
      expect(find.text('OCR listo'), findsOneWidget);
      expect(profile!.placeIds, {'es-gdp-entidad-894'});
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('invalid phone profile never opens the gated OCR child', (
    tester,
  ) async {
    final db = PostalConfigurationDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = PostalConfigurationStore(
      database: db,
      reference: riderbizNavarraPostalCatalog,
      metadata: navarraPostalMetadata,
    );
    await tester.runAsync(() async {
      await store.loadOrCreate();
      await db.customStatement(
        "UPDATE postal_area_profiles SET context_json='invalid'",
      );
    });
    var built = false;
    await tester.pumpWidget(
      MaterialApp(
        home: PersistentPostalScope(
          database: db,
          builder: (context, catalog, chosen, save) {
            built = true;
            return const Text('OCR');
          },
        ),
      ),
    );
    await waitForPostalLoad(tester);
    await tester.pumpAndSettle();
    expect(built, isFalse);
    expect(find.textContaining('No se pudo recuperar'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
