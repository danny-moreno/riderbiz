import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/dashboard/dashboard_overview.dart';
import 'package:riderbiz_mobile/features/dashboard/dashboard_screen.dart';
import 'package:riderbiz_mobile/features/team/team_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workday_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Poppins');
    for (final name in ['Poppins-Regular.ttf', 'Poppins-SemiBold.ttf', 'Poppins-Bold.ttf']) {
      loader.addFont(rootBundle.load('assets/fonts/$name'));
    }
    await loader.load();
  });
  for (final dark in [false, true]) {
    for (final reduced in [false, true]) {
      testWidgets('Android pages replace directly without blending; navigation stays fixed dark=$dark reduced=$reduced',
        (tester) async {
          final navigator = GlobalKey<NavigatorState>();
          await tester.pumpWidget(MaterialApp(
            theme: riderBizTheme(
                brightness: dark ? Brightness.dark : Brightness.light),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
              child: child!,
            ),
            home: Scaffold(
              body: Navigator(
                key: navigator,
                onGenerateRoute: (_) => MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('Origen')),
                ),
              ),
              bottomNavigationBar: DashboardNavigation(
                destinations: const [
                  NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Inicio'),
                  NavigationDestination(icon: Icon(Icons.calendar_today_outlined), label: 'Jornada'),
                  NavigationDestination(icon: Icon(Icons.route_outlined), label: 'Reparto'),
                  NavigationDestination(icon: Icon(Icons.groups_outlined), label: 'Equipo'),
                  NavigationDestination(icon: Icon(Icons.more_horiz), label: 'Más'),
                ],
                selectedIndex: 0,
                onSelected: (_) {},
              ),
            ),
          ));
          await tester.pumpAndSettle();
          final nav = find.byKey(const Key('riderbiz-navigation-surface'));
          final navBounds = tester.getRect(nav);
          const targetKey = Key('transition-geometry-probe');
          final route = MaterialPageRoute<void>(
            builder: (_) => const Scaffold(
              body: Center(child: SizedBox(key: targetKey, width: 120, height: 80)),
            ),
          );
          final popped = navigator.currentState!.push(route);
          expect(route.transitionDuration, Duration.zero);
          expect(route.reverseTransitionDuration, Duration.zero);
          await tester.pump();
          final probe = find.byKey(targetKey);
          final destinationBounds = tester.getRect(probe);
          for (final ms in [16, 24, 40, 80]) {
            await tester.pump(Duration(milliseconds: ms));
            expect(tester.getRect(probe), destinationBounds);
            expect(tester.getRect(nav), navBounds);
            expect(find.ancestor(of: probe, matching: find.byType(ScaleTransition)), findsNothing);
            expect(find.ancestor(of: probe, matching: find.byType(SlideTransition)), findsNothing);
            expect(find.ancestor(of: probe, matching: find.byType(FadeTransition)), findsNothing);
            expect(find.text('Origen').hitTestable(), findsNothing);
          }
          await tester.pumpAndSettle();
          navigator.currentState!.pop();
          await tester.pump();
          for (final ms in [16, 24, 40]) {
            await tester.pump(Duration(milliseconds: ms));
            expect(probe, findsNothing);
            expect(find.text('Origen').hitTestable(), findsOneWidget);
            expect(tester.getRect(nav), navBounds);
          }
          await tester.pumpAndSettle();
          await popped;
          await route.completed;
          expect(find.text('Origen'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.android),
      );
    }
  }

  testWidgets('switching sections replaces the visible page without an intermediate home frame',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final store = WorkspaceStore(memoryOnly: true);
      addTearDown(store.dispose);
      await tester.pumpWidget(MaterialApp(
        theme: riderBizTheme(),
        home: DashboardScreen(
          store: store,
          database: database,
          validationBuilder: (_) => const SizedBox(),
        ),
      ));
      await tester.pumpAndSettle();
      final navigation = find.byKey(const Key('dashboard-bottom-navigation'));
      await tester.tap(find.descendant(of: navigation, matching: find.text('Equipo')));
      await tester.pumpAndSettle();
      expect(find.byType(TeamScreen), findsOneWidget);
      await tester.tap(find.descendant(of: navigation, matching: find.text('Jornada')));
      await tester.pump();
      expect(find.byType(WorkdayScreen), findsOneWidget);
      expect(find.byType(TeamScreen).hitTestable(), findsNothing);
      expect(find.text('Al mando').hitTestable(), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(TeamScreen), findsNothing);
      expect(find.byType(WorkdayScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
