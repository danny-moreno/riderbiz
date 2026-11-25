import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart'
    show RiderBizDatabase;
import 'package:riderbiz_mobile/features/simulation/simulation_session.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_team.dart';
import 'package:riderbiz_mobile/features/team/team_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

void main() {
  for (final dark in [false, true]) {
    for (final confirm in [false, true]) {
      testWidgets('nested simulation team dialog closes correctly dark=$dark confirm=$confirm',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 844);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
          addTearDown(database.close);
          final store = WorkspaceStore(memoryOnly: true, isSimulation: true)
            ..setup = {
              'role': 'owner',
              'simulationWorkers': <Map<String, dynamic>>[
                {'id': 'EXISTING', 'name': 'Trabajador anterior'},
              ],
            };
          addTearDown(store.dispose);
          final session = SimulationSession(store, database);
          final navigator = GlobalKey<NavigatorState>();
          await tester.pumpWidget(MaterialApp(
            theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
            home: Navigator(
              key: navigator,
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (context) => Scaffold(body: Center(child: TextButton(
                  onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
                    builder: (_) => SimulationTeamScreen(session: session,
                      presentation: AccountPresentation.owner))),
                  child: const Text('Abrir equipo de prueba')))),
              ),
            ),
          ));
          await tester.tap(find.text('Abrir equipo de prueba'));
          await tester.pumpAndSettle();
          expect(navigator.currentState!.canPop(), isTrue);
          final add = find.byKey(const Key('team-add-driver'));
          expect(add.hitTestable(), findsOneWidget);
          await tester.tap(add);
          await tester.pumpAndSettle();
          expect(find.text('Confirmar trabajador'), findsOneWidget);
          expect(store.setup['simulationWorkers'], hasLength(1));
          expect(store.setup['simulationTicketConsumed'], isFalse);
          await tester.tap(find.text(confirm ? 'Confirmar enlace' : 'Cancelar'));
          await tester.pumpAndSettle();
          expect(find.text('Confirmar trabajador'), findsNothing);
          expect(find.byKey(const Key('team-owner-screen')), findsOneWidget);
          expect(navigator.currentState!.canPop(), isTrue,
            reason: 'Closing the root dialog must preserve the nested team route.');
          expect(store.setup['simulationWorkers'], hasLength(confirm ? 2 : 1));
          expect(store.setup['simulationTicketConsumed'], confirm);
          final workers = store.setup['simulationWorkers'] as List;
          expect((workers.first as Map)['id'], 'EXISTING');
          expect(tester.widget<FilledButton>(add).onPressed, isNotNull);
          if (confirm) {
            expect(find.text('Trabajador agregado al equipo de prueba.'), findsOneWidget);
          } else {
            await tester.tap(add);
            await tester.pumpAndSettle();
            expect(find.text('Confirmar trabajador'), findsOneWidget);
            await tester.tap(find.text('Cancelar'));
            await tester.pumpAndSettle();
            expect(store.setup['simulationWorkers'], hasLength(1));
            expect(find.text('Confirmar trabajador'), findsNothing);
          }
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
        }, variant: TargetPlatformVariant.only(TargetPlatform.android));
    }
  }
}
