import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart'
    show RiderBizDatabase;
import 'package:riderbiz_mobile/features/route_optimization/accepted_route_store.dart';
import 'package:riderbiz_mobile/features/workspace/native_route_engine.dart';
import 'package:riderbiz_mobile/features/workspace/workday_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workday_summary_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/features/workspace/workday_summary.dart';

class _NoRoute extends NativeRouteEngine {
  _NoRoute(RiderBizDatabase database) : super(database: database);
  @override
  Future<AcceptedRouteSnapshot?> load(WorkspaceStore store) async => null;
}

void main() {
  testWidgets(
    'reparto exposes closing review and preserves legacy scheduled services in the report',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      final store = WorkspaceStore(memoryOnly: true, isSimulation: true)
        ..name = 'Repartidor ficticio'
        ..setup = {'workRouteId': 'CLOSE-UI', 'role': 'owner'}
        ..shiftStarted = true
        ..jobs = [
          {
            'id': 1,
            'kind': 'delivery',
            'status': 'pending',
            'zone': 'A1',
            'address': 'Calle ficticia',
            'stop': 'S1',
            'fixture': true,
          },
        ];
      addTearDown(store.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: WorkdayScreen(
            store: store,
            database: db,
            engine: _NoRoute(db),
            initialResume: true,
          ),
        ),
      );
      await tester.pump();
      final close = find.byKey(const Key('close-workday'));
      expect(close, findsNothing);
      final menu = find.byTooltip('Más');
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(close, findsOneWidget);
      await tester.tapAt(const Offset(12, 450));
      await tester.pumpAndSettle();
      await store.rescheduleWorkJob(
        1,
        DateTime(2026, 12, 15),
        at: DateTime(2026, 11, 7),
      );
      await tester.pumpAndSettle();
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(close);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      // RB-RUTA-040 P4: one window, closed with its main action.
      expect(find.byKey(const Key('closure-summary')), findsOneWidget);
      await tester.tap(find.byKey(const Key('closure-confirm')));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(store.workdayClosed, isTrue);
      expect(store.shiftStarted, isFalse);
      // Danny, 05-12-2026: the close opens «Cuentas» on the day, with the report.
      expect(find.byKey(const Key('accounts-screen')), findsOneWidget);
      expect(find.byKey(const Key('accounts-workday-saved')), findsOneWidget);
      expect(find.byKey(const Key('accounts-result')), findsOneWidget);
      expect(find.byKey(const Key('accounts-period-label')), findsOneWidget);
      expect(find.byKey(ValueKey('accounts-activity-${store.currentWorkdayClosure!['id']}')), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Entregas para otro día: 1'), 250,
        scrollable: find.descendant(of: find.byKey(const Key('accounts-list')),
          matching: find.byType(Scrollable)).first);
      expect(find.text('Entregas para otro día: 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(db.close);
    },
  );

  testWidgets('new workday starts from preparation only after confirmation and keeps the old close',
    (tester) async {
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      final store = WorkspaceStore(memoryOnly: true, isSimulation: true)
        ..name = 'Prueba'
        ..setup = {'workRouteId': 'PREVIOUS', 'role': 'owner'}
        ..jobs = [{'id': 1, 'kind': 'delivery', 'status': 'delivered', 'fixture': true}];
      addTearDown(store.dispose);
      await store.closeWorkday();
      await tester.pumpWidget(MaterialApp(home: WorkdayScreen(
        store: store, database: db, engine: _NoRoute(db))));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('closed-workday-preparation')), findsOneWidget);
      await tester.tap(find.byKey(const Key('begin-next-workday')));
      await tester.pumpAndSettle();
      expect(store.workdayId, 'PREVIOUS');
      await tester.tap(find.text('Volver'));
      await tester.pumpAndSettle();
      expect(store.workdayClosed, isTrue);
      await tester.tap(find.byKey(const Key('begin-next-workday')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Empezar nueva jornada'));
      await tester.pumpAndSettle();
      expect(store.workdayClosed, isFalse);
      expect(store.workdayClosures.single['id'], 'PREVIOUS');
      expect(store.jobs, isEmpty);
      expect(find.byKey(const Key('closed-workday-preparation')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(db.close);
    });

  testWidgets(
    'basic closure view exposes work and expenses without business income',
    (tester) async {
      final summary = WorkdaySummary.build(
        id: 'S',
        worker: 'Trabajador ficticio',
        jobs: [
          {
            'id': 1,
            'kind': 'delivery',
            'status': 'delivered',
            'carrierId': 'C',
            'carrierName': 'Operador',
            'tariffId': 'T',
            'tariffVersionSnapshot': 1,
            'unitPriceMinorSnapshot': 125,
            'currencySnapshot': 'EUR',
          },
        ],
        expenses: [],
        at: DateTime(2026, 11, 4),
        simulation: true,
        role: 'employee',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: WorkdaySummaryScreen(summary: summary, employee: true),
        ),
      );
      expect(find.text('Gastos de trabajo'), findsOneWidget);
      expect(find.text('Informe económico'), findsNothing);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.textContaining('Ingresos registrados'), findsNothing);
      expect(find.textContaining('Resultado en EUR'), findsNothing);
      expect(find.text('Resultado registrado'), findsNothing);
      expect(find.text('Ingresos por operador'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
