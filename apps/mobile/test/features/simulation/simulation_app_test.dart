import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart'
    show RiderBizDatabase;
import 'package:riderbiz_mobile/features/simulation/simulation_app.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_session.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

void main() {
  testWidgets(
    'simulation banner survives profile navigation and exit restores the real screen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      String? raw;
      debugPrint('SIM-TEST: preparando la base y los almacenes de prueba');
      final fixture = await tester.runAsync(() async {
        // All queues must be created in this real async zone. Constructing a
        // WorkspaceStore in the fake clock before runAsync leaves its initial
        // Future.value waiting for fake microtasks while runAsync awaits it.
        final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
        final demo = WorkspaceStore(
          isSimulation: true,
          readData: () async => raw,
          writeData: (value) async => raw = value,
        );
        final real = WorkspaceStore(memoryOnly: true)
          ..name = 'Cuenta real conservada';
        try {
          await SimulationSession(demo, db).reset().timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw TestFailure(
              'La preparación de la simulación no terminó en 10 segundos.',
            ),
          );
          return (database: db, demo: demo, real: real);
        } catch (_) {
          await db.close();
          demo.dispose();
          real.dispose();
          rethrow;
        }
      });
      final db = fixture!.database;
      final demo = fixture.demo;
      final real = fixture.real;
      addTearDown(db.close);
      addTearDown(demo.dispose);
      addTearDown(real.dispose);
      debugPrint('SIM-TEST: abriendo el simulador');
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => SimulationApp(store: demo, database: db),
                  ),
                ),
                child: Text(real.name),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text(real.name));
      final dashboard = find.byKey(const Key('riderbiz-approved-workspace'));
      for (var frame = 0; frame < 60 && dashboard.evaluate().isEmpty; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        dashboard,
        findsOneWidget,
        reason: 'El Dashboard del simulador debe aparecer sin una espera indefinida.',
      );
      expect(find.text('MODO SIMULACIÓN · Datos ficticios'), findsOneWidget);
      expect(demo.name, 'Alex · Repartidor de prueba');
      expect(
        find.descendant(
          of: find.byKey(const Key('approved-profile')),
          matching: find.text('Hola, ${demo.name}.'),
        ),
        findsOneWidget,
      );
      debugPrint('SIM-TEST: comprobando perfil y franja persistente');
      await tester.tap(find.byTooltip('Personalizar perfil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('MODO SIMULACIÓN · Datos ficticios'), findsOneWidget);
      expect(find.byKey(const Key('profile-given-name')), findsOneWidget);
      debugPrint('SIM-TEST: volviendo a la cuenta real');
      await tester.tap(find.byTooltip('Volver a mi cuenta'));
      // flush() belongs to the real async zone used by the persistent fixture.
      // Let its continuation request the pop before advancing the route clock.
      await tester.runAsync(
        () => demo.flush().timeout(const Duration(seconds: 10)),
      );
      final realScreen = find.text(real.name);
      final simulator = find.byType(SimulationApp, skipOffstage: false);
      for (
        var frame = 0;
        frame < 20 &&
            (realScreen.evaluate().isEmpty || simulator.evaluate().isNotEmpty);
        frame++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        realScreen,
        findsOneWidget,
        reason: 'La cuenta real debe reaparecer tras guardar y cerrar la simulación.',
      );
      expect(
        simulator,
        findsNothing,
        reason: 'La transición debe retirar la ruta completa del simulador.',
      );
      expect(find.text('MODO SIMULACIÓN · Datos ficticios'), findsNothing);
      expect(real.jobs, isEmpty);
      expect(real.expenses, isEmpty);
      expect(real.setup, isEmpty);
      expect(raw, isNotNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
