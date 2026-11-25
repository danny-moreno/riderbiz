import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/dashboard/dashboard_overview.dart';
import 'package:riderbiz_mobile/features/onboarding/riderbiz_bubble_frame.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

void main() {
  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('navigation leaves the content visible size=$size dark=$dark scale=$scale',
          (tester) async {
            await tester.binding.setSurfaceSize(size);
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final navigator = GlobalKey<NavigatorState>();
            await tester.pumpWidget(MaterialApp(
              navigatorKey: navigator,
              theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scale),
                  padding: const EdgeInsets.only(top: 24, bottom: 24),
                  viewPadding: const EdgeInsets.only(top: 24, bottom: 24)),
                child: RiderBizBubbleFrame(navigator: navigator, child: child!)),
              home: Scaffold(
                body: const SizedBox.expand(key: Key('navigation-regression-body'),
                  child: Center(child: Text('Contenido visible'))),
                bottomNavigationBar: DashboardNavigation(
                  destinations: const [
                    NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Inicio'),
                    NavigationDestination(icon: Icon(Icons.calendar_today_outlined), label: 'Jornada'),
                    NavigationDestination(icon: Icon(Icons.route_outlined), label: 'Reparto'),
                    NavigationDestination(icon: Icon(Icons.groups_outlined), label: 'Equipo'),
                    NavigationDestination(icon: Icon(Icons.open_in_new), label: ''),
                  ], selectedIndex: 0, onSelected: (_) {})),
            ));
            await tester.pumpAndSettle();
            final bar = tester.getRect(find.byKey(const Key('riderbiz-navigation-surface')));
            final body = tester.getRect(find.byKey(const Key('navigation-regression-body')));
            final minimize = tester.getRect(find.byKey(const Key('riderbiz-minimize-bubble')));
            expect(bar.height, lessThan(size.height * .35),
              reason: 'La barra no puede consumir la altura del contenido.');
            expect(body.height, greaterThan(size.height * .65));
            expect(body.bottom, closeTo(bar.top, .01));
            expect(find.text('Contenido visible').hitTestable(), findsOneWidget);
            expect(minimize.size, const Size(60, 60));
            expect(minimize.top, greaterThanOrEqualTo(bar.top));
            expect(minimize.bottom, lessThanOrEqualTo(bar.bottom));
            final divider = tester.getTopLeft(find.byKey(const Key('dashboard-nav-divider')));
            expect(divider.dy - minimize.top, closeTo(7, .01));
            expect(minimize.center.dx, closeTo(bar.center.dx, .01));
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
            await tester.pumpAndSettle();
          }, variant: TargetPlatformVariant.only(TargetPlatform.android));
      }
    }
  }
}
