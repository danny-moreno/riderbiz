// RB-RUTA-040 P4: close the day in 2 taps with pending services returned to
// their operator. Synthetic data only.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/parcel_workflow.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

Map<String, dynamic> job(int id, String status, {String kind = 'delivery', String brand = 'GLS'}) => {
  'id': id, 'stop': 'S$id', 'kind': kind, 'status': status, 'visibleBrand': brand,
  'address': 'Calle Ulzama 23, 1D', 'fixture': true,
};

void main() {
  test('all unresolved services return to the operator in one write', () async {
    final store = WorkspaceStore(memoryOnly: true);
    await store.replaceWorkload([
      job(1, 'pending'), job(2, 'pending', kind: 'pickup'), job(3, 'pending'),
    ], 'R');
    await store.recordWorkResult(3, 'delivered');
    await store.returnWorkJobsToOperator([1, 2]);
    final closure = await store.closeWorkday();
    expect(store.workdayClosed, isTrue);
    expect(closure['delivered'], 1);
    expect(closure['returnedToOperator'], 1);
    expect(closure['pending'], 0);
    expect(closure['incomeByCurrency'], isEmpty);
    // A repeated request never creates another closure.
    expect((await store.closeWorkday())['id'], closure['id']);
  });

  test('if one service cannot be returned, none is', () async {
    final store = WorkspaceStore(memoryOnly: true);
    await store.replaceWorkload([job(1, 'pending'), job(2, 'pending')], 'R');
    await store.recordWorkResult(2, 'delivered');
    await expectLater(store.returnWorkJobsToOperator([1, 2]), throwsStateError);
    expect(store.jobs.first['status'], 'pending');
  });

  testWidgets('one window: summary by operator, conservative default action', (tester) async {
    final jobs = [job(1, 'delivered'), job(2, 'pending'), job(3, 'absent', brand: 'Amazon')];
    String? choice;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => TextButton(
      onPressed: () async {
        choice = await showDialog<String>(context: context,
            builder: (_) => WorkdayClosureDialog(jobs: jobs, pending: jobs.skip(1).toList()));
      },
      child: const Text('abrir'),
    ))));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Entregados: 1'), findsOneWidget);
    expect(find.text('Sin efectuar: 2 (1 GLS · 1 Amazon)'), findsOneWidget);
    expect(find.text('Devolver 2 y cerrar'), findsOneWidget);
    expect(find.textContaining('Entregar'), findsNothing);
    await tester.tap(find.byKey(const Key('closure-confirm')));
    await tester.pumpAndSettle();
    expect(choice, 'close');
  });
}
