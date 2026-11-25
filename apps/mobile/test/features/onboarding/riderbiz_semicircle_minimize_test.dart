import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/dashboard/dashboard_overview.dart';
import 'package:riderbiz_mobile/features/onboarding/riderbiz_bubble_frame.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';
import 'package:riderbiz_mobile/theme/riderbiz_palette.dart';

void main() {
  const channel = MethodChannel('riderbiz/bubble');
  setUpAll(() async {
    final loader = FontLoader('Poppins');
    for (final name in ['Poppins-Regular.ttf', 'Poppins-SemiBold.ttf', 'Poppins-Bold.ttf']) {
      loader.addFont(rootBundle.load('assets/fonts/$name'));
    }
    await loader.load();
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Widget app(GlobalKey<NavigatorState> navigator, {
    bool dark = false, double scale = 1, bool withNavigation = true,
    ValueChanged<int>? onSelected,
  }) => MaterialApp(
    navigatorKey: navigator,
    theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(scale),
        padding: const EdgeInsets.only(top: 24, bottom: 24),
        viewPadding: const EdgeInsets.only(top: 24, bottom: 24),
      ),
      child: RiderBizBubbleFrame(navigator: navigator, child: child!),
    ),
    home: Builder(builder: (context) => Scaffold(
      extendBody: withNavigation && RiderBizBubbleDock.overlapOf(context) > 0,
      body: RiderBizBubbleBackdrop(
        enabled: withNavigation,
        child: const ColoredBox(
          key: Key('minimize-screen-backdrop'), color: Colors.blue,
          child: SafeArea(child: Center(child: Text('Pantalla de prueba')))),
      ),
      bottomNavigationBar: !withNavigation ? null : DashboardNavigation(
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Inicio'),
          NavigationDestination(icon: DashboardNavIcon(DashboardGlyph.workday), label: 'Jornada'),
          NavigationDestination(icon: Icon(Icons.route_outlined), label: 'Reparto'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), label: 'Equipo'),
          NavigationDestination(icon: Icon(Icons.more_horiz), label: 'Más'),
        ],
        selectedIndex: 0,
        onSelected: onSelected ?? (_) {},
      ),
    )),
  );

  for (final width in [320.0, 390.0]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('minimize occupies the center slot with a single accessible icon width=$width dark=$dark scale=$scale',
          (tester) async {
            await tester.binding.setSurfaceSize(Size(width, 900));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final navigator = GlobalKey<NavigatorState>();
            var calls = 0;
            var selectedTab = -1;
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(channel, (call) async {
                  expect(call.method, 'minimize');
                  calls++;
                  return 'minimized';
                });
            await tester.pumpWidget(app(navigator, dark: dark, scale: scale,
                onSelected: (index) => selectedTab = index));
            await tester.pumpAndSettle();
            final button = find.byKey(const Key('riderbiz-minimize-bubble'));
            expect(button, findsOneWidget);
            final bounds = tester.getRect(button);
            final navigation = tester.getRect(find.byKey(const Key('riderbiz-navigation-surface')));
            final backdrop = tester.getRect(find.byKey(const Key('minimize-screen-backdrop')));
            expect(backdrop.bottom, closeTo(navigation.top, .01));
            expect(bounds.center.dx, closeTo(navigation.center.dx, .01));
            expect(bounds.top, greaterThanOrEqualTo(navigation.top));
            expect(bounds.bottom, lessThanOrEqualTo(navigation.bottom));
            expect(bounds.size, const Size(60, 60));
            expect(find.text('Minimizar'), findsNothing);
            expect(find.text('Más'), findsNothing);
            final style = tester.widget<IconButton>(button).style!;
            for (final label in ['Inicio', 'Jornada', 'Reparto', 'Equipo']) {
              expect(find.text(label).hitTestable(), findsOneWidget);
            }
            final navMaterial = tester.widget<Material>(
                find.byKey(const Key('riderbiz-navigation-surface')));
            expect(navMaterial.color, dark ? RiderBizPalette.navyInk : Colors.white);
            expect(IconTheme.of(tester.element(find.byIcon(Icons.home))).color,
                dark ? RiderBizPalette.paper : RiderBizPalette.navyInk);
            expect(find.byWidgetPredicate((w) => w is DashboardNavIcon && w.glyph == DashboardGlyph.workday), findsOneWidget);
            final inactiveColor = tester.widget<Text>(find.text('Jornada')).style!.color!;
            expect(inactiveColor, dark ? const Color(0xFFD5DBEA) : RiderBizPalette.light.muted);
            expect(find.text('Burbuja'), findsNothing);
            final positions = [
              tester.getCenter(find.text('Inicio')).dx,
              tester.getCenter(find.text('Jornada')).dx,
              bounds.center.dx,
              tester.getCenter(find.text('Reparto')).dx,
              tester.getCenter(find.text('Equipo')).dx,
            ];
            expect(positions, orderedEquals(positions.toList()..sort()));
            await tester.tap(find.text('Reparto'));
            await tester.pump();
            expect(selectedTab, 2);
            final background = style.backgroundColor!.resolve({})!;
            final foreground = style.foregroundColor!.resolve({})!;
            expect(background, RiderBizPalette.volt);
            expect(foreground, RiderBizPalette.navyInk);
            final a = background.computeLuminance(), b = foreground.computeLuminance();
            expect((math.max(a, b) + .05) / (math.min(a, b) + .05), greaterThanOrEqualTo(4.5));
            final navInk = navMaterial.color!.computeLuminance();
            final navText = inactiveColor.computeLuminance();
            expect((math.max(navInk, navText) + .05) /
                (math.min(navInk, navText) + .05), greaterThanOrEqualTo(4.5));
            await tester.tapAt(Offset(bounds.center.dx, bounds.top + 2));
            await tester.pumpAndSettle();
            expect(calls, 1);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
            await tester.pumpAndSettle();
          },
          variant: TargetPlatformVariant.only(TargetPlatform.android),
        );

        testWidgets('minimize keeps its dock and geometry under dialogs sheets and menus width=$width dark=$dark scale=$scale',
          (tester) async {
            await tester.binding.setSurfaceSize(Size(width, 900));
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final navigator = GlobalKey<NavigatorState>();
            var calls = 0;
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(channel, (call) async {
                  calls++;
                  return 'minimized';
                });
            await tester.pumpWidget(app(navigator, dark: dark, scale: scale));
            await tester.pumpAndSettle();
            final button = find.byKey(const Key('riderbiz-minimize-bubble'));
            final navigation = find.byKey(const Key('riderbiz-navigation-surface'));
            final bounds = tester.getRect(button);
            final navBounds = tester.getRect(navigation);
            final backdropBounds = tester.getRect(find.byKey(const Key('minimize-screen-backdrop')));
            final originalElement = tester.element(button);
            void expectAnchored() {
              expect(button, findsOneWidget);
              expect(tester.element(button), same(originalElement));
              expect(tester.getRect(button), bounds);
              expect(tester.getRect(navigation), navBounds);
              expect(tester.getRect(find.byKey(const Key('minimize-screen-backdrop'))), backdropBounds);
              expect(find.ancestor(of: button,
                  matching: find.byType(RiderBizBubbleDock)), findsOneWidget);
            }

            final dialog = showDialog<void>(context: navigator.currentContext!,
              barrierDismissible: false,
              builder: (_) => const AlertDialog(title: Text('Revisar pendiente')));
            await tester.pumpAndSettle();
            expectAnchored();
            await tester.tapAt(bounds.center);
            await tester.pumpAndSettle();
            expect(calls, 0); // The modal barrier still blocks background actions.
            expect(find.text('Revisar pendiente'), findsOneWidget);
            navigator.currentState!.pop();
            await dialog;
            await tester.pumpAndSettle();
            expectAnchored();

            final sheet = showModalBottomSheet<void>(
              context: navigator.currentContext!, isDismissible: false,
              enableDrag: false,
              builder: (_) => const SizedBox(height: 160,
                child: Center(child: Text('Intentar más tarde'))));
            await tester.pumpAndSettle();
            expectAnchored();
            navigator.currentState!.pop();
            await sheet;
            await tester.pumpAndSettle();
            expectAnchored();

            final menu = showMenu<int>(context: navigator.currentContext!,
              position: const RelativeRect.fromLTRB(100, 60, 10, 10),
              items: const [PopupMenuItem(value: 1, child: Text('Opciones de reparto'))]);
            await tester.pumpAndSettle();
            expectAnchored();
            navigator.currentState!.pop();
            await menu;
            await tester.pumpAndSettle();
            expectAnchored();
            await tester.tap(button);
            await tester.pumpAndSettle();
            expect(calls, 1);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
            await tester.pumpAndSettle();
          },
          variant: TargetPlatformVariant.only(TargetPlatform.android),
        );
      }
    }
  }

  testWidgets('standalone screens retain one button and a pending native call cannot repeat',
    (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      final pending = Completer<String>();
      var calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) {
            calls++;
            return pending.future;
          });
      await tester.pumpWidget(app(navigator, withNavigation: false));
      await tester.pumpAndSettle();
      final button = find.byKey(const Key('riderbiz-minimize-bubble'));
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pump();
      expect(tester.widget<IconButton>(button).onPressed, isNull);
      pending.complete('minimized');
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(tester.widget<IconButton>(button).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('root navigation transfers the single action to standalone pages and back',
    (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(app(navigator));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('riderbiz-minimize-bubble')), findsOneWidget);
      final route = navigator.currentState!.push<void>(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Center(child: Text('Otra pantalla'))),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Otra pantalla'), findsOneWidget);
      expect(find.byKey(const Key('riderbiz-minimize-bubble')), findsOneWidget);
      navigator.currentState!.pop();
      await route;
      await tester.pumpAndSettle();
      final button = find.byKey(const Key('riderbiz-minimize-bubble'));
      expect(button, findsOneWidget);
      final navigation = tester.getRect(find.byKey(const Key('riderbiz-navigation-surface')));
      expect(tester.getRect(button).top, greaterThanOrEqualTo(navigation.top));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
