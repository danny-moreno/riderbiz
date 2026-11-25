import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/onboarding/riderbiz_native_app.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/features/startup/native_build.dart';
import 'package:riderbiz_mobile/theme/riderbiz_palette.dart';

void main() {
  testWidgets(
    'all ten native steps save then transition to approved Dashboard',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(480, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = WorkspaceStore(memoryOnly: true);
      store.setup = {
        'areas': [
          {
            'id': 'municipality:31258',
            'name': 'Villava / Atarrabia',
            'cps': ['31610'],
            'municipalityId': '31258',
            'relationStatus': 'pending',
            'automaticAssignmentAllowed': false,
          },
        ],
      };
      await tester.pumpWidget(
        RiderBizNativeApp(
          store: store,
          database: db,
          localReview: true,
          validationBuilder: (_) => const SizedBox(),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> next() async {
        final theme = Theme.of(tester.element(find.byType(AppBar)));
        expect(theme.scaffoldBackgroundColor, RiderBizPalette.paper);
        expect(theme.appBarTheme.backgroundColor, RiderBizPalette.paper);
        final button = find.byKey(const Key('setup-next'));
        await tester.scrollUntilVisible(
          button,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(button);
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 700));
          await tester.runAsync(() async {
            await rootBundle.loadString('assets/data/territory.json');
            await db.select(db.logisticsOperators).get();
          });
        }
        await tester.pumpAndSettle();
      }

      await next(); // 1
      await tester.enterText(
        find.byType(TextField).first,
        'rider@example.invalid',
      );
      await next(); // 2
      expect(find.text('Verifica tu cuenta'), findsOneWidget);
      await next(); // 3
      await tester.tap(find.byType(CheckboxListTile).at(0));
      await tester.tap(find.byType(CheckboxListTile).at(1));
      await next(); // 4
      await tester.enterText(find.byType(TextField).first, 'Danny');
      await next(); // 5
      await tester.tap(find.text('Autónomo'));
      await next(); // 6
      await tester.scrollUntilVisible(
        find.text('DHL'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('DHL'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('delivery-DHL')),
        '1,25',
      );
      await tester.enterText(find.byKey(const ValueKey('pickup-DHL')), '2,25');
      await next(); // 7
      expect(find.text('Tu zona de trabajo'), findsOneWidget);
      await next(); // 8
      final draw = find.text('Revisar y dibujar distribución');
      await tester.ensureVisible(draw);
      await tester.pumpAndSettle();
      await tester.tap(draw);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('customize-vehicle-layout')));
      await tester.pumpAndSettle();
      final save = find.text('Guardar distribución');
      await tester.scrollUntilVisible(
        save,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      await next(); // 9
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Persona de prueba');
      await tester.enterText(fields.at(1), 'TEST-NO-FISCAL');
      await tester.enterText(fields.at(2), 'Dirección ficticia');
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await next(); // 10
      expect(find.text('Todo listo para empezar'), findsOneWidget);
      await next();
      await tester.runAsync(() async {
        await db.select(db.logisticsOperators).get();
      });
      await tester.pump(const Duration(milliseconds: 2600));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('approved-profile')), findsOneWidget);
      expect(find.text('Hola, Danny.'), findsOneWidget);
      if (const bool.fromEnvironment('LOCAL_UI_REVIEW')) {
        expect(find.byKey(const Key('native-build-label')), findsOneWidget);
        expect(find.text('Revisión $nativeBuildRevision'), findsOneWidget);
      }
      expect(store.setup['completed'], isTrue);
      expect(store.setup['identityVerified'], isFalse);
      expect(store.setup['subscriptionActive'], isFalse);
      expect(store.zones, isNotEmpty);
      final rates = await db.select(db.operatorTariffs).get();
      expect(rates.single.unitPriceMinor, 125);
      expect(rates.single.pickupUnitPriceMinor, 225);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'normal launch never bypasses unconfigured identity using a saved review setup',
    (tester) async {
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = WorkspaceStore(memoryOnly: true);
      store.setup = {'completed': true, 'reviewOnly': true};
      store.appearance = 'dark';
      await tester.pumpWidget(
        RiderBizNativeApp(
          store: store,
          database: db,
          localReview: false,
          validationBuilder: (_) => const SizedBox(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Entrar en revisión local'), findsNothing);
      expect(find.byKey(const Key('approved-profile')), findsNothing);
      final access = find.text('Contraseña y huella digital');
      expect(access, findsOneWidget);
      expect(
        Theme.of(tester.element(access)).scaffoldBackgroundColor,
        RiderBizPalette.night,
      );
    },
  );
}
