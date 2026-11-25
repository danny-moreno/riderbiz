import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/onboarding/riderbiz_onboarding.dart';
import 'package:riderbiz_mobile/features/onboarding/territory_selector.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

Map<String, dynamic> locality(String id, String name, List<String> cps) => {
  'id': 'municipality:$id',
  'kind': 'municipality',
  'name': name,
  'municipalityId': id,
  'cps': cps,
  'country': 'ES',
  'province': id.substring(0, 2),
  'relationStatus': 'pending',
  'automaticAssignmentAllowed': false,
};

Future<void> ready(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(() async {
      await rootBundle.loadString('assets/data/territory.json');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
  }
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 5),
  );
}

Future<void> open(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<void> pick(WidgetTester tester, String query, String id) async {
  await tester.enterText(
    find.byKey(
      ValueKey(
        'territory-search-${id.startsWith('municipality:') ? 'territory-municipalities' : 'neighborhoods-${id.substring(0, 5)}'}',
      ),
    ),
    query,
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(ValueKey('choose-$id')));
  await tester.tap(find.byKey(ValueKey('choose-$id')));
  await tester.pumpAndSettle();
}

Future<void> closeDropdown(WidgetTester tester, String fieldId) async {
  await open(tester, ValueKey('close-$fieldId'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await rootBundle.loadString('assets/data/territory.json');
  });
  testWidgets(
    'step 7 saves two localities and two barrios and restores them on reopening',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      String? disk;
      final store = WorkspaceStore(
        readData: () async => disk,
        writeData: (raw) async => disk = raw,
      );
      store.setup = {
        'step': 7,
        'areas': [
          locality('31258', 'Villava/Atarrabia', ['31610']),
        ],
      };
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      Future<void> mount(WorkspaceStore current) async {
        await tester.pumpWidget(
          MaterialApp(
            home: RiderBizOnboarding(
              store: current,
              database: db,
              onCompleted: () {},
              localReview: true,
            ),
          ),
        );
        await ready(tester);
      }

      await mount(store);
      await open(tester, const Key('territory-municipalities'));
      await pick(tester, 'Pamplona', 'municipality:31201');
      await closeDropdown(tester, 'territory-municipalities');
      await open(tester, const ValueKey('neighborhoods-31201'));
      await pick(tester, 'San Juan', '31201:b:san-juan-donibane');
      await pick(tester, 'Txantrea', '31201:b:txantrea');
      await closeDropdown(tester, 'neighborhoods-31201');
      final areas = (store.setup['areas'] as List).cast<Map>();
      expect(areas.map((a) => a['municipalityId']).toSet(), {'31201', '31258'});
      expect(areas.where((a) => a['kind'] == 'neighborhood'), hasLength(2));
      expect(areas.any((a) => a['id'] == 'municipality:31201'), isFalse);
      expect(
        areas.firstWhere((a) => a['id'] == '31201:b:san-juan-donibane')['cps'],
        ['31011'],
      );
      expect(areas.firstWhere((a) => a['id'] == '31201:b:txantrea')['cps'], [
        '31015',
      ]);
      expect(
        areas.every((a) => a['automaticAssignmentAllowed'] == false),
        isTrue,
      );
      expect(find.textContaining('2 localidades · 2 barrios'), findsOneWidget);
      expect(disk, isNotNull);
      await tester.pumpWidget(const SizedBox());
      final restored = WorkspaceStore(
        readData: () async => disk,
        writeData: (raw) async => disk = raw,
      );
      await restored.load();
      await mount(restored);
      expect(find.textContaining('2 localidades · 2 barrios'), findsOneWidget);
      expect(
        jsonEncode(restored.setup['areas']),
        jsonEncode(store.setup['areas']),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'checks stay inside the dropdown; closing and changing province retain selections',
    (tester) async {
      var selected = [
        locality('31258', 'Villava/Atarrabia', ['31610']),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, update) => Scaffold(
              body: SingleChildScrollView(
                child: TerritorySelector(
                  selected: selected,
                  onChanged: (next) => update(() => selected = next),
                ),
              ),
            ),
          ),
        ),
      );
      await ready(tester);
      await open(tester, const Key('territory-municipalities'));
      await pick(tester, 'Pamplona', 'municipality:31201');
      expect(find.byType(BottomSheet), findsNothing);
      expect(
        find.byKey(const Key('territory-options-territory-municipalities')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const ValueKey('choose-municipality:31201')),
            )
            .value,
        isTrue,
      );
      await pick(tester, 'Burlada', 'municipality:31060');
      expect(selected, hasLength(3));
      await closeDropdown(tester, 'territory-municipalities');
      await open(tester, const Key('territory-municipalities'));
      await tester.enterText(
        find.byKey(const Key('territory-search-territory-municipalities')),
        'Pamplona',
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const ValueKey('choose-municipality:31201')),
            )
            .value,
        isTrue,
      );
      await closeDropdown(tester, 'territory-municipalities');
      final province = tester.widget<DropdownMenu<String>>(
        find.byKey(const ValueKey('province-31')),
      );
      province.onSelected!('08');
      await tester.pumpAndSettle();
      await open(tester, const Key('territory-municipalities'));
      await pick(tester, 'Barcelona', 'municipality:08019');
      await closeDropdown(tester, 'territory-municipalities');
      expect(selected.map((a) => a['municipalityId']).toSet(), {
        '31258',
        '31201',
        '31060',
        '08019',
      });
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'each barrio supports one or all CP without changing its neighboring selection',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var selected = [
        locality('08019', 'Barcelona', ['08001', '08002', '08003']),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, update) => Scaffold(
              body: SingleChildScrollView(
                child: TerritorySelector(
                  selected: selected,
                  onChanged: (next) => update(() => selected = next),
                ),
              ),
            ),
          ),
        ),
      );
      await ready(tester);
      await open(tester, const ValueKey('neighborhoods-08019'));
      await pick(tester, 'el Raval', '08019:MUNICIPAL_NEIGHBORHOOD:01');
      await pick(tester, 'el Barri Gòtic', '08019:MUNICIPAL_NEIGHBORHOOD:02');
      await closeDropdown(tester, 'neighborhoods-08019');
      const id = '08019:MUNICIPAL_NEIGHBORHOOD:01';
      final other = List<String>.from(
        selected.firstWhere(
              (a) => a['id'] == '08019:MUNICIPAL_NEIGHBORHOOD:02',
            )['cps']
            as List,
      );
      for (final cp in ['08002', '08007', '08038', '08039']) {
        await open(tester, ValueKey('cp-$id-$cp'));
      }
      expect(selected.firstWhere((a) => a['id'] == id)['cps'], ['08001']);
      await open(tester, const ValueKey('all-cp-$id'));
      expect(selected.firstWhere((a) => a['id'] == id)['cps'], hasLength(5));
      expect(
        selected.firstWhere(
          (a) => a['id'] == '08019:MUNICIPAL_NEIGHBORHOOD:02',
        )['cps'],
        other,
      );
      expect(
        selected.every((a) => a['automaticAssignmentAllowed'] == false),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'failed persistence rolls back areas; next is disabled until a later save finishes',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var fail = true;
      Completer<void>? gate;
      final store = WorkspaceStore(
        readData: () async => null,
        writeData: (raw) async {
          if (fail) throw StateError('disk error');
          if (gate != null) await gate.future;
        },
      );
      store.setup = {
        'step': 7,
        'areas': [
          locality('31258', 'Villava/Atarrabia', ['31610']),
        ],
      };
      final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await tester.pumpWidget(
        MaterialApp(
          home: RiderBizOnboarding(
            store: store,
            database: db,
            onCompleted: () {},
            localReview: true,
          ),
        ),
      );
      await ready(tester);
      await open(tester, const Key('territory-municipalities'));
      await pick(tester, 'Pamplona', 'municipality:31201');
      expect(store.setup['areas'], hasLength(1));
      expect(
        find.text('No se pudo guardar la selección. Reintenta.'),
        findsOneWidget,
      );
      fail = false;
      gate = Completer<void>();
      await tester.tap(find.byKey(const ValueKey('choose-municipality:31201')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.scrollUntilVisible(
        find.byKey(const Key('setup-next')),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('setup-next')))
            .onPressed,
        isNull,
      );
      gate.complete();
      await tester.pumpAndSettle();
      expect(store.setup['areas'], hasLength(2));
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('setup-next')))
            .onPressed,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'removing one locality preserves the others and cannot empty the last CP accidentally',
    (tester) async {
      var selected = [
        locality('31258', 'Villava/Atarrabia', ['31610']),
        locality('31060', 'Burlada/Burlata', ['31600']),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, update) => Scaffold(
              body: SingleChildScrollView(
                child: TerritorySelector(
                  selected: selected,
                  onChanged: (next) => update(() => selected = next),
                ),
              ),
            ),
          ),
        ),
      );
      await ready(tester);
      await open(tester, const ValueKey('remove-city-31060'));
      expect(selected.single['municipalityId'], '31258');
      await open(tester, const ValueKey('cp-municipality:31258-31610'));
      expect(selected.single['cps'], ['31610']);
      expect(
        find.text('Conserva al menos un CP o quita la localidad.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('multiselect stays usable at 320px with the keyboard visible', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var selected = [
      locality('31258', 'Villava/Atarrabia', ['31610']),
    ];
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(viewInsets: const EdgeInsets.only(bottom: 300)),
          child: child!,
        ),
        home: StatefulBuilder(
          builder: (context, update) => Scaffold(
            body: SingleChildScrollView(
              child: TerritorySelector(
                selected: selected,
                onChanged: (next) => update(() => selected = next),
              ),
            ),
          ),
        ),
      ),
    );
    await ready(tester);
    await open(tester, const Key('territory-municipalities'));
    await pick(tester, 'Burlada', 'municipality:31060');
    await closeDropdown(tester, 'territory-municipalities');
    expect(
      find.byKey(const Key('territory-search-territory-municipalities')),
      findsNothing,
    );
    expect(selected, hasLength(2));
    expect(tester.takeException(), isNull);
  });
}
