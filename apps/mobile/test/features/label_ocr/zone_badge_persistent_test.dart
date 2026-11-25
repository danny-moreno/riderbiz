import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/animated_zone_badge.dart';

// Danny, 23/11/2026: the load-zone notice stays visible until the next
// confirmed reading and uses the colour set in the zone configuration.
void main() {
  Widget badge(String ref, String zone, Color color) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 120,
          height: 120,
          child: AnimatedZoneBadge(
            readingReference: ref,
            zoneIdentifier: zone,
            persistent: true,
            zoneColor: color,
          ),
        ),
      ),
    ),
  );

  testWidgets('persistent badge stays and takes the zone colour', (tester) async {
    const green = Color(0xFF2E7D32);
    await tester.pumpWidget(badge('saved-1', 'A', green));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('A'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('A'), findsOneWidget);
    final surface = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('label-zone-badge-surface')),
    );
    final gradient = (surface.decoration as BoxDecoration).gradient!;
    expect(gradient.colors.first, green);

    await tester.pumpWidget(badge('saved-2', 'B', const Color(0xFFFFEB3B)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('A'), findsNothing);
    expect(find.text('B'), findsOneWidget);
  });
}
