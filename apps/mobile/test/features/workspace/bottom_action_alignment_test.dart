import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/dashboard/dashboard_screen.dart';
import 'package:riderbiz_mobile/features/onboarding/riderbiz_bubble_frame.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';
import 'package:riderbiz_mobile/theme/riderbiz_logo.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Poppins');
    for (final name in ['Poppins-Regular.ttf', 'Poppins-SemiBold.ttf', 'Poppins-Bold.ttf']) {
      loader.addFont(rootBundle.load('assets/fonts/$name'));
    }
    await loader.load();
  });

  for (final dark in [false, true]) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('team and preparation share the lower action edge dark=$dark scale=$scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 1000);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
        addTearDown(database.close);
        final store = WorkspaceStore(memoryOnly: true)
          ..appearance = dark ? 'dark' : 'light';
        addTearDown(store.dispose);
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(MaterialApp(
          navigatorKey: navigator,
          theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: const EdgeInsets.only(top: 24, bottom: 24),
              viewPadding: const EdgeInsets.only(top: 24, bottom: 24),
              textScaler: TextScaler.linear(scale),
              disableAnimations: true,
            ),
            child: RiderBizBubbleFrame(navigator: navigator, child: child!),
          ),
          home: DashboardScreen(database: database, store: store,
            validationBuilder: (_) => const SizedBox()),
        ));
        await tester.pumpAndSettle();
        expect(MediaQuery.sizeOf(tester.element(find.byType(DashboardScreen))),
          const Size(390, 1000));
        final homeHeader = tester.getRect(find.byType(AppBar));
        final homeLogoSize = tester.getSize(find.byType(RiderBizHeaderLogo));
        expect(homeLogoSize.width, closeTo(390 / 3, .1));
        final navigation = find.byKey(const Key('dashboard-bottom-navigation'));
        await tester.tap(find.descendant(of: navigation, matching: find.text('Jornada')));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byType(AppBar)).height, closeTo(homeHeader.height, .1));
        final route = find.byKey(const Key('workday-prepare-route'));
        final minimize = find.byKey(const Key('riderbiz-minimize-bubble'));
        final routeBounds = tester.getRect(route);
        final minimizeBounds = tester.getRect(minimize);
        final navigationBounds = tester.getRect(navigation);
        expect(navigationBounds.top - routeBounds.bottom, closeTo(0, 1.1));
        expect(minimizeBounds.top, greaterThanOrEqualTo(navigationBounds.top));
        expect(minimizeBounds.right, lessThanOrEqualTo(navigationBounds.right));
        expect(minimizeBounds.height, greaterThanOrEqualTo(48));

        await tester.tap(find.descendant(of: navigation, matching: find.text('Equipo')));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byType(AppBar)).height, closeTo(homeHeader.height, .1));
        expect(tester.getSize(find.byType(RiderBizHeaderLogo)), homeLogoSize);
        final add = find.byKey(const Key('team-add-driver'));
        expect(add.hitTestable(), findsOneWidget);
        expect(tester.getRect(add).bottom, closeTo(routeBounds.bottom, .1));
        expect(tester.getRect(minimize), minimizeBounds);
        expect(tester.getRect(navigation), navigationBounds);
        expect(tester.getSize(add).height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      }, variant: TargetPlatformVariant.only(TargetPlatform.android));
    }
  }
}
