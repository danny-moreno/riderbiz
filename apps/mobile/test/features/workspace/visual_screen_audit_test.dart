import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/onboarding/riderbiz_onboarding.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await rootBundle.loadString('assets/data/territory.json');
  });
  for (final dark in [false, true]) {
    testWidgets(
      'all ten setup steps keep legible controls at 320px dark=$dark',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 700));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        for (var step = 0; step <= 10; step++) {
          final store = WorkspaceStore(memoryOnly: true)..name = 'Danny';
          store.setup = {
            'step': step,
            'role': 'owner',
            'areas': <Map<String, dynamic>>[],
            'rates': {
              'DHL': {'delivery': '1.25', 'pickup': '2.25'},
            },
          };
          await tester.pumpWidget(
            MaterialApp(
              theme: riderBizTheme(
                brightness: dark ? Brightness.dark : Brightness.light,
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.2)),
                child: child!,
              ),
              home: RiderBizOnboarding(
                key: ValueKey('$dark-$step'),
                store: store,
                database: db,
                localReview: true,
                onCompleted: () {},
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 30));
          });
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Initial viewport at step $step',
          );
          for (var i = 0; i < 4; i++) {
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -450),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Scroll $i at step $step',
            );
          }
          expect(find.byKey(const Key('setup-next')), findsOneWidget);
          await tester.pumpWidget(const SizedBox());
          store.dispose();
        }
      },
    );
    testWidgets(
      'selected chips and primary text retain readable contrast dark=$dark',
      (tester) async {
        final theme = riderBizTheme(
          brightness: dark ? Brightness.dark : Brightness.light,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: FilterChip(
                label: const Text('Zona activa'),
                selected: true,
                onSelected: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final foreground = DefaultTextStyle.of(
          tester.element(find.text('Zona activa')),
        ).style.color!;
        final a = foreground.computeLuminance(), b = lime.computeLuminance();
        expect(
          (max(a, b) + .05) / (min(a, b) + .05),
          greaterThanOrEqualTo(4.5),
        );
        final heading = theme.textTheme.headlineMedium!.color!
            .computeLuminance();
        final background = theme.scaffoldBackgroundColor.computeLuminance();
        expect(
          (max(heading, background) + .05) / (min(heading, background) + .05),
          greaterThanOrEqualTo(4.5),
        );
      },
    );
  }
}
