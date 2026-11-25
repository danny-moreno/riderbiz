import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_scenario.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_scope.dart';
import 'package:riderbiz_mobile/features/simulation/simulation_team.dart';
import 'package:riderbiz_mobile/features/team/team_screen.dart';
import 'package:riderbiz_mobile/features/workspace/accounts_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_logo.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

WorkspaceStore fixture() => WorkspaceStore(memoryOnly: true, isSimulation: true)
  ..name = 'Administrador' ..setup = SimulationScenario.configuration(DateTime(2026, 11, 11, 16));
Widget app(Widget child, {bool dark = false, double scale = 1}) => MaterialApp(
  theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
  builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(
    textScaler: TextScaler.linear(scale), disableAnimations: true), child: child!), home: child);
TeamScreen screen(WorkspaceStore store) => TeamScreen(store: store,
  initialDate: DateTime(2026, 11, 11), presentation: AccountPresentation.owner, simulation: store.isSimulation);

void main() {
  setUpAll(() async {
    final loader = FontLoader('Poppins');
    for (final name in ['Poppins-Regular.ttf', 'Poppins-SemiBold.ttf', 'Poppins-Bold.ttf']) {
      loader.addFont(rootBundle.load('assets/fonts/$name'));
    }
    await loader.load();
  });
  for (final width in [320.0, 390.0]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('team cards search and open the same private account width=$width dark=$dark scale=$scale', (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 850));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final store = fixture(); addTearDown(store.dispose);
          final before = jsonEncode(store.setup);
          await tester.pumpWidget(app(screen(store), dark: dark, scale: scale)); await tester.pumpAndSettle();
          expect(find.byType(RiderBizLogo), findsOneWidget);
          final list = find.descendant(of: find.byKey(const Key('team-roster-list')), matching: find.byType(Scrollable)).first;
          Future<void> visible(Finder target, [double delta = 180]) async {
            await tester.scrollUntilVisible(target, delta, scrollable: list); await tester.pumpAndSettle();
          }
          final search = find.byKey(const Key('team-search'));
          await visible(search); await tester.enterText(search, '0000rbt'); await tester.pumpAndSettle();
          final card = find.byKey(const ValueKey('team-member-SIM-PAT'));
          await visible(card); expect(find.text('Peugeot Partner'), findsOneWidget);
          expect(find.text('0000 RBT'), findsOneWidget);
          expect(find.descendant(of: card, matching: find.text('2,20 €')), findsOneWidget);
          expect(tester.getSize(card).height, greaterThanOrEqualTo(48));
          await tester.tap(card); await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('team-account-SIM-PAT')), findsOneWidget);
          expect(find.byType(RiderBizLogo), findsOneWidget);
          expect(find.byType(AccountsScreen), findsOneWidget);
          expect(tester.widget<Text>(find.byKey(const Key('team-account-name'))).data, 'Pat · trabajador de prueba');
          final accountList = find.descendant(of: find.byKey(const Key('accounts-list')), matching: find.byType(Scrollable)).first;
          await tester.scrollUntilVisible(find.byKey(const Key('accounts-result')), 180, scrollable: accountList);
          await tester.pumpAndSettle();
          expect(tester.widget<Text>(find.byKey(const Key('accounts-result'))).data, '1,90 €');
          await tester.pageBack(); await tester.pumpAndSettle();
          await visible(search, -180); await tester.enterText(search, 'sin coincidencias'); await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('team-member-SIM-PAT')), findsNothing);
          expect(find.textContaining('No hay coincidencias.'), findsOneWidget);
          await tester.tap(find.byTooltip('Limpiar búsqueda')); await tester.pumpAndSettle();
          final add = find.byKey(const Key('team-add-driver'));
          await visible(add); expect(find.text('Añadir repartidor'), findsOneWidget);
          expect(tester.getSize(add).height, greaterThanOrEqualTo(48));
          expect(jsonEncode(store.setup), before); expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox()); await tester.pumpAndSettle();
        });
      }
    }
  }
  testWidgets('global simulation banner is not repeated; details remain accessible and add stays reachable', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = fixture(); addTearDown(store.dispose); var alerts = 0;
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(),
      builder: (context, child) => SimulationScope(active: true, open: (_) async {},
        child: Column(children: [const Material(child: Text('MODO SIMULACIÓN · Datos ficticios')),
          Expanded(child: child!)])),
      home: TeamScreen(store: store, simulation: true, presentation: AccountPresentation.owner,
        initialDate: DateTime(2026, 11, 11), onAlerts: () => alerts++,
        extraChildren: const [Text('Ensayo local: conserva los datos reales.'),
          ExpansionTile(title: Text('Resúmenes guardados'), children: [
            ListTile(title: Text('Pat'), subtitle: Text('2 servicios')),
          ])])));
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp('datos ficticios', caseSensitive: false)), findsOneWidget);
    expect(find.text('Ensayo local: conserva los datos reales.'), findsNothing);
    final add = find.byKey(const Key('team-add-driver'));
    expect(add.hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('Más')); await tester.pumpAndSettle();
    await tester.tap(find.text('Información del equipo')); await tester.pumpAndSettle();
    expect(find.text('Ensayo local: conserva los datos reales.'), findsOneWidget);
    await tester.tap(find.text('Resúmenes guardados')); await tester.pumpAndSettle();
    expect(find.text('2 servicios'), findsOneWidget);
    await tester.tap(find.text('Cerrar')); await tester.pumpAndSettle();
    expect(add.hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('Avisos')); expect(alerts, 1);
    expect(store.setup['simulationWorkers'] as List, hasLength(1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox()); await tester.pumpAndSettle();
  });

  testWidgets('missing account and van stay pending rather than borrowing administrator data', (tester) async {
    final store = fixture(); addTearDown(store.dispose);
    (store.setup['simulationWorkers'] as List).add({'id': 'MISSING', 'name': 'Lucía'});
    store.jobs = [{'id': 'PRIVATE', 'kind': 'delivery', 'status': 'delivered', 'unitPriceMinorSnapshot': 999999}];
    await tester.pumpWidget(app(screen(store))); await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('team-search')), 'lucia'); await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('team-member-MISSING'));
    await tester.ensureVisible(card); await tester.pumpAndSettle();
    expect(find.text('Sin furgoneta asignada'), findsOneWidget);
    expect(find.text('Pendiente de datos'), findsOneWidget);
    expect(find.text('2,20 €'), findsNothing);
    await tester.tap(card); await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('accounts-result'))).data, '—');
    expect(find.textContaining('Pendiente de recibir'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox()); await tester.pumpAndSettle();
  });
  testWidgets('real workspace never renders simulation members and add remains explicit about connection', (tester) async {
    final store = WorkspaceStore(memoryOnly: true)..setup = SimulationScenario.configuration(DateTime(2026, 11, 11));
    addTearDown(store.dispose);
    await tester.pumpWidget(app(screen(store))); await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('team-member-SIM-PAT')), findsNothing);
    expect(find.text('SIMULACIÓN · DATOS FICTICIOS'), findsNothing);
    expect(find.text('Vinculación entre cuentas pendiente'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('team-add-driver')));
    await tester.tap(find.byKey(const Key('team-add-driver'))); await tester.pumpAndSettle();
    expect(find.byKey(const Key('team-message')), findsOneWidget);
    expect(store.setup['simulationWorkers'] as List, hasLength(1));
    expect(tester.takeException(), isNull);
  });
  testWidgets('add driver preserves confirmation and refreshes roster only after confirmed pairing', (tester) async {
    final store = fixture(); addTearDown(store.dispose); final gateway = SimulationTeamGateway(store);
    await tester.pumpWidget(app(TeamScreen(store: store, presentation: AccountPresentation.owner,
      simulation: true, initialDate: DateTime(2026, 11, 11), gateway: gateway,
      readQr: (_) async => (await gateway.issueWorkerTicket()).qrValue)));
    await tester.pumpAndSettle();
    final add = find.byKey(const Key('team-add-driver'));
    await tester.ensureVisible(add); await tester.tap(add); await tester.pumpAndSettle();
    expect(store.setup['simulationWorkers'] as List, hasLength(1));
    await tester.tap(find.text('Cancelar')); await tester.pumpAndSettle();
    expect(store.setup['simulationWorkers'] as List, hasLength(1));
    await tester.ensureVisible(add); await tester.tap(add); await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar enlace')); await tester.pumpAndSettle();
    expect(store.setup['simulationWorkers'] as List, hasLength(2));
    final id = (store.setup['simulationWorkers'] as List).last['id'];
    final list = find.descendant(of: find.byKey(const Key('team-roster-list')), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.byKey(ValueKey('team-member-$id')), -180, scrollable: list); await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('team-member-$id')), findsOneWidget);
    expect(find.text('Pendiente de datos'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox()); await tester.pumpAndSettle();
  });
  testWidgets('employee keeps QR view and cannot see owner roster or income', (tester) async {
    final store = fixture()..setup['role'] = 'employee'; addTearDown(store.dispose);
    await tester.pumpWidget(app(TeamScreen(store: store, presentation: AccountPresentation.employee)));
    await tester.pumpAndSettle();
    expect(find.text('Generar mi QR'), findsOneWidget);
    expect(find.byKey(const Key('team-roster-list')), findsNothing);
    expect(find.text('Ingresos registrados hoy'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
