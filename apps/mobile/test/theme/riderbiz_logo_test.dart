import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/theme/riderbiz_logo.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

void main() {
  for (final background in [surface, ink, const Color(0xFF172125)]) {
    testWidgets(
      'original color logo variant matches the actual surface ${background.toARGB32()}',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: riderBizTheme(
              brightness: background == surface
                  ? Brightness.light
                  : Brightness.dark,
            ),
            home: Scaffold(
              backgroundColor: background,
              body: const Center(child: RiderBizLogo()),
            ),
          ),
        );
        await tester.runAsync(
          () => precacheImage(
            AssetImage(RiderBizLogo.assetOn(background)),
            tester.element(find.byType(RiderBizLogo)),
          ),
        );
        await tester.pump();
        final image = tester.widget<Image>(find.byType(Image));
        expect(
          (image.image as AssetImage).assetName,
          background == surface
              ? 'assets/brand/riderbiz-color-light.png'
              : 'assets/brand/riderbiz-color-dark.png',
        );
        expect(
          image.color,
          isNull,
          reason: 'Do not turn the approved color artwork back into a monochrome negative.',
        );
        expect(image.semanticLabel, 'RiderBiz');
        expect(image.fit, BoxFit.contain);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'dark theme on a white app-bar still selects the normal color logo',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: riderBizTheme(brightness: Brightness.dark),
          home: const Scaffold(
            body: RiderBizLogo(backgroundColor: Colors.white),
          ),
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      expect(
        (image.image as AssetImage).assetName,
        'assets/brand/riderbiz-color-light.png',
      );
      expect(image.color, isNull);
    },
  );
}
