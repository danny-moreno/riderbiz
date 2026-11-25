import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart'
    show RiderBizDatabase;
import 'package:riderbiz_mobile/features/dashboard/dashboard_screen.dart';
import 'package:riderbiz_mobile/features/startup/riderbiz_startup_gate.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

void main() {
  testWidgets(
    'real Dashboard data load releases startup without creating tasks',
    (tester) async {
      final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: riderBizTheme(),
            home: RiderBizStartupGate(
              dashboardBuilder: (_, ready, failed) => DashboardScreen(
                database: database,
                store: WorkspaceStore(memoryOnly: true),
                onInitialLoadReady: ready,
                onInitialLoadFailure: failed,
                validationBuilder: (_) => const Scaffold(),
              ),
            ),
          ),
        );
        expect(
          find.byKey(const Key('riderbiz-startup-loading')),
          findsOneWidget,
        );
        await tester.runAsync(() async {
          await database.select(database.syntheticPackages).get();
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 2400));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('riderbiz-startup-loading')), findsNothing);
        expect(
          find.byKey(const Key('approved-profile')),
          findsOneWidget,
        );
        final tasks = await tester.runAsync(
          () => database.select(database.syntheticPackages).get(),
        );
        expect(tasks, isEmpty);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(database.close);
      }
    },
  );
}
