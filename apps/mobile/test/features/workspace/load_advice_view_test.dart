import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/capture_assignment/load_zone_sync.dart';
import 'package:riderbiz_mobile/features/route_optimization/load_advice.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';
import 'package:riderbiz_mobile/features/workspace/load_advice_view.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

// Carga recomendada (diseño aprobado por Danny el 05-12-2026, claro y oscuro).
// Synthetic zones and positions only.

const _point = RouteCoordinate(latitude: 42.80, longitude: -1.64);

Map<String, dynamic> _zone(String label, double y, String area) =>
    {'label': label, 'name': label, 'color': 0xFF22C8B7, 'x': 0.08, 'y': y, 'w': 0.84, 'h': 0.24, 'areaIds': [area]};

List<Map<String, dynamic>> _stops(String zone, double north) => [
  for (var i = 0; i < 4; i++)
    {'kind': 'delivery', 'status': 'pending', 'zone': zone, 'lat': 42.8 + north + i * 0.0002, 'lon': -1.64},
];

Future<WorkspaceStore> _store() async {
  final day1 = DateTime.now().subtract(const Duration(days: 1));
  final zones = [_zone('B2', 0.04, 'txantrea'), _zone('C3', 0.36, 'burlada'), _zone('A1', 0.68, 'casco')];
  final store = WorkspaceStore(memoryOnly: true)
    ..zones = zones
    ..setup = {
      'areas': [
        {'id': 'txantrea', 'name': 'Txantrea'}, {'id': 'burlada', 'name': 'Burlada'},
        {'id': 'casco', 'name': 'C. Antiguo'},
      ],
      'loadPoints': LoadAdvice.withPoint(LoadAdvice.withPoint([], _point, day1), _point, DateTime.now()),
    };
  // Casco Antiguo is far and loaded next to the doors; Txantrea is near and at the back.
  await store.saveLoadAdvice(LoadAdvice.analyse(zones: zones, point: _point,
      jobs: [..._stops('A1', 0.05), ..._stops('B2', 0.005), ..._stops('C3', 0.02)]));
  return store;
}

Future<void> _capture(WidgetTester tester, String name) async {
  const folder = String.fromEnvironment('LOAD_ADVICE_REVIEW_DIR');
  if (folder.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('review')));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(folder).create(recursive: true);
    await File('$folder/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

class _Close extends StatefulWidget {
  const _Close(this.store);
  final WorkspaceStore store;
  @override
  State<_Close> createState() => _CloseState();
}

class _CloseState extends State<_Close> {
  @override
  Widget build(BuildContext context) => Scaffold(body: ListView(padding: const EdgeInsets.all(12), children: [
    const Text('He guardado tu jornada.'),
    loadAdviceNotice(context, widget.store, () => setState(() {})),
  ]));
}

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Poppins');
    for (final name in ['Regular', 'SemiBold', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Poppins-$name.ttf'));
    }
    await fonts.load();
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  for (final dark in [false, true]) {
    testWidgets('close notice and recommendation screen, dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = await _store();
      addTearDown(store.dispose);
      await tester.pumpWidget(RepaintBoundary(key: const Key('review'), child: MaterialApp(debugShowCheckedModeBanner: false,
        theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
        home: _Close(store))));
      await tester.pumpAndSettle();
      expect(find.text('Para mañana: tu carga se puede organizar mejor'), findsOneWidget);
      expect(find.textContaining('Ahorrarías unos'), findsOneWidget);
      await _capture(tester, 'aviso_cierre_${dark ? 'oscuro' : 'claro'}');
      await tester.tap(find.byKey(const Key('load-advice-view')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('load-advice-screen')), findsOneWidget);
      expect(find.textContaining('Txantrea se reparte primero'), findsOneWidget);
      expect(find.textContaining('C. Antiguo se reparte al final'), findsOneWidget);
      expect(find.textContaining('Aplicar recomendación · −'), findsOneWidget);
      await _capture(tester, 'recomendacion_${dark ? 'oscuro' : 'claro'}');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('«Aplicar recomendación» swaps the areas, keeps the zones, and the notice goes', (tester) async {
    final store = await _store();
    addTearDown(store.dispose);
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(brightness: Brightness.light), home: _Close(store)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('load-advice-view')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('load-advice-apply')));
    await tester.pumpAndSettle();
    expect(store.zones.map((z) => z['label']), ['B2', 'C3', 'A1']);
    expect(store.zones.map((z) => z['areaIds']), [['casco'], ['burlada'], ['txantrea']]);
    expect(store.zones.last['y'], 0.68);
    expect(find.byKey(const Key('load-advice-card')), findsNothing);
  });

  testWidgets('«Mantener actual» keeps the van and the notice does not come back', (tester) async {
    final store = await _store();
    addTearDown(store.dispose);
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(brightness: Brightness.light), home: _Close(store)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('load-advice-keep')));
    await tester.pumpAndSettle();
    expect(store.zones.map((z) => z['areaIds']), [['txantrea'], ['burlada'], ['casco']]);
    expect(find.byKey(const Key('load-advice-card')), findsNothing);
    expect(loadAdviceAtClose(store), isNull);
  });

  test('the reader learns where each locality goes now', () async {
    final store = await _store();
    addTearDown(store.dispose);
    final advice = loadAdviceAtClose(store)!;
    List<LoadZoneChange>? sent;
    await applyLoadAdviceToVan(store, advice, sync: (changes) async {
      sent = changes;
      return changes.length;
    });
    expect(sent!.map((c) => c.label), advice.moved);
  });
}
