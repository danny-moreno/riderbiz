import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/startup/pending_access_reminder.dart';
import 'package:riderbiz_mobile/features/startup/riderbiz_startup_gate.dart';

void main() {
  const minimum = Duration(milliseconds: 2400);
  const loadingKey = Key('riderbiz-startup-loading');

  testWidgets('early data cannot bypass the visible loading minimum', (
    tester,
  ) async {
    late VoidCallback ready;
    var revealed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderBizStartupGate(
          onRevealed: () => revealed++,
          dashboardBuilder: (_, onReady, onFailure) {
            ready = onReady;
            return const Scaffold(body: Text('Dashboard preparado'));
          },
        ),
      ),
    );
    expect(find.byKey(loadingKey), findsOneWidget);
    ready();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Dashboard preparado'), findsNothing);
    expect(revealed, 0);
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pumpAndSettle();
    expect(find.text('Dashboard preparado'), findsOneWidget);
    expect(find.byKey(loadingKey), findsNothing);
    expect(revealed, 1);
    ready();
    await tester.pump();
    expect(revealed, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('elapsed time cannot bypass data readiness', (tester) async {
    late VoidCallback ready;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderBizStartupGate(
          dashboardBuilder: (_, onReady, onFailure) {
            ready = onReady;
            return const Scaffold(body: Text('Dashboard tardío'));
          },
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    expect(find.byKey(loadingKey), findsOneWidget);
    ready();
    await tester.pumpAndSettle();
    expect(find.text('Dashboard tardío'), findsOneWidget);
  });

  testWidgets('retry ignores stale callbacks and keeps the readiness gate', (
    tester,
  ) async {
    late VoidCallback ready;
    late VoidCallback fail;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderBizStartupGate(
          dashboardBuilder: (_, onReady, onFailure) {
            ready = onReady;
            fail = onFailure;
            return const Scaffold(body: Text('Dashboard recuperado'));
          },
        ),
      ),
    );
    final oldReady = ready;
    final oldFailure = fail;
    fail();
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsOneWidget);
    await tester.tap(find.byKey(const Key('riderbiz-startup-retry')));
    await tester.pump();
    oldReady();
    oldFailure();
    await tester.pump(minimum);
    expect(find.text('Dashboard recuperado'), findsNothing);
    expect(find.text('Reintentar'), findsNothing);
    ready();
    await tester.pumpAndSettle();
    expect(find.text('Dashboard recuperado'), findsOneWidget);
  });

  testWidgets('timeout offers retry rather than opening an unready Dashboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RiderBizStartupGate(
          loadTimeout: const Duration(seconds: 4),
          dashboardBuilder: (_, onReady, onFailure) =>
              const Scaffold(body: Text('No listo')),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('No listo'), findsNothing);
  });

  testWidgets('reduced motion and enlarged text fit a small screen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    late VoidCallback ready;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: const TextScaler.linear(1.8),
          ),
          child: child!,
        ),
        home: RiderBizStartupGate(
          dashboardBuilder: (_, onReady, onFailure) {
            ready = onReady;
            return const Scaffold(body: Text('Inicio'));
          },
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
    ready();
    await tester.pump(minimum);
    await tester.pumpAndSettle();
    expect(find.text('Inicio'), findsOneWidget);
  });

  testWidgets('disposing a pending load cancels timers and late callbacks', (
    tester,
  ) async {
    late VoidCallback ready;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderBizStartupGate(
          dashboardBuilder: (_, onReady, onFailure) {
            ready = onReady;
            return const Scaffold();
          },
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    ready();
    await tester.pump(const Duration(seconds: 30));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the access reminder explicitly describes an unimplemented feature',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: PendingAccessReminder())),
      );
      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      expect(find.text('Configuración pendiente'), findsOneWidget);
      expect(
        find.textContaining('todavía no está implementada'),
        findsOneWidget,
      );
      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    },
  );
}
