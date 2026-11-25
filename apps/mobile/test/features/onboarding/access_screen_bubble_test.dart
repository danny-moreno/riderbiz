import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/onboarding/native_access_screen.dart';
import 'package:riderbiz_mobile/features/onboarding/riderbiz_bubble_frame.dart';

void main() {
  testWidgets('the identification screen shows no RiderBiz bubble; work screens keep it', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final navigator = GlobalKey<NavigatorState>();
    Future<void> show(Widget home) async {
      await tester.pumpWidget(MaterialApp(navigatorKey: navigator,
        builder: (context, child) => RiderBizBubbleFrame(navigator: navigator, child: child!),
        home: home));
      await tester.pumpAndSettle();
    }
    await show(RiderBizBubbleDock(child: NativeAccessScreen(localReview: true, onReview: () {})));
    expect(find.byKey(const Key('riderbiz-minimize-bubble')), findsNothing);
    await show(const Scaffold(body: Text('Trabajo')));
    expect(find.byKey(const Key('riderbiz-minimize-bubble')), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });
}
