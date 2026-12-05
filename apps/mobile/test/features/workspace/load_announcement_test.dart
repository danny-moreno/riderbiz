// RB-RUTA-040 P2: slot in the van and announcement at reading time.
// Synthetic data only.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/saved_reading_strip.dart';
import 'package:riderbiz_mobile/features/workspace/load_announcement.dart';
import 'package:riderbiz_mobile/features/workspace/stop_code.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

Map<String, dynamic> zone(String label, double x, double y) =>
    {'label': label, 'x': x, 'y': y, 'w': .29, 'h': .42};

void main() {
  // Default four-zone van of the vehicle editor: cab at the top.
  final van = [
    zone('A1', .04, .05), zone('B2', .67, .05), zone('C3', .04, .53), zone('D4', .67, .53),
  ];

  test('the slot comes from the zone drawn in the vehicle', () {
    expect(vehicleSlotFor(van, 'A1'), 'Delante izquierda');
    expect(vehicleSlotFor(van, 'b2'), 'Delante derecha');
    expect(vehicleSlotFor(van, 'C3'), 'Detrás izquierda');
    expect(vehicleSlotFor(van, 'D4'), 'Detrás derecha');
    expect(vehicleSlotFor([{'label': 'M', 'x': .3, 'y': .3, 'w': .4, 'h': .4}], 'M'), 'Centro');
    expect(vehicleSlotFor(van, 'Z9'), isNull);
    expect(vehicleSlotFor(van, null), isNull);
  });

  test('the announcement holds only the ID and the slot', () {
    expect(placementLine('A1-07', 'Delante izquierda'), 'A1-07 · Delante izquierda');
    expect(spokenPlacement('A1-07', 'Delante izquierda'), 'Parada 7. Delante izquierda.');
    expect(spokenPlacement('A-02', 'Delante izquierda', piece: 2), 'Parada 2. Paquete 2. Delante izquierda.');
    expect(spokenPlacement('A-01', null), 'Zona á. Parada 1.');
    expect(spokenPlacement('07', null), 'Parada 7.');
    expect(spokenPlacement('BC12-10', null), 'Zona be, ce, 12. Parada 10.');
    expect(spokenZone('W'), 'uve doble');
    expect(placementLine('A-02', 'Centro', piece: 3), 'A-02·3 · Centro');
  });

  test('a reserved ID is the one the stop keeps in the workday', () async {
    final store = WorkspaceStore(memoryOnly: true);
    Future<String> book(String key, String capture) async {
      final b = await store.reserveStopCode(routeId: 'OCR-LOAD-1', stopKey: key, zone: 'A1', captureId: capture);
      return '${b.code}|${b.piece}';
    }
    final a = await book('S:1', 'c1');
    final again = await book('S:1', 'c1');
    final b = await book('S:2', 'c2');
    final c = await book('S:1', 'c4');
    expect([a, again, b, c], ['A1-01|1', 'A1-01|1', 'A1-02|1', 'A1-01|2']);
    // The load reaches the workday in another order: IDs and pieces do not move.
    await store.replaceWorkload([
      {'id': '2', 'captureId': 'c2', 'stop': 'S:2', 'zone': 'A1', 'status': 'pending'},
      {'id': '3', 'captureId': 'c3', 'stop': 'S:3', 'zone': 'A1', 'status': 'pending'},
      {'id': '4', 'captureId': 'c4', 'stop': 'S:1', 'zone': 'A1', 'status': 'pending'},
      {'id': '1', 'captureId': 'c1', 'stop': 'S:1', 'zone': 'A1', 'status': 'pending'},
    ], 'OCR-LOAD-1');
    final byId = {for (final j in store.jobs) j['id']: '${j[stopCodeKey]}|${j[stopPieceKey]}'};
    expect(byId, {'1': 'A1-01|1', '2': 'A1-02|1', '3': 'A1-03|1', '4': 'A1-01|2'});
  });

  test('four labels of one address read with small differences: one ID, four pieces', () async {
    // Danny 1/12/2026: the same address announced as 1, 2, 3, 2.
    final store = WorkspaceStore(memoryOnly: true);
    final keys = [
      'ADDRESS:ES:31610:villava:Ulzama|7',
      'ADDRESS:ES:31610:villava:Ulzarna|7',
      'ADDRESS:ES:31610:villava:UIzama|7',
      'ADDRESS:ES:31610:villava:Ulzarna|7',
    ];
    final said = [
      for (var i = 0; i < keys.length; i++)
        await store.reserveStopCode(routeId: 'OCR-LOAD-1', stopKey: keys[i], zone: 'A', captureId: 'c$i'),
    ];
    expect(said.map((b) => '${b.code}|${b.piece}'), ['A-01|1', 'A-01|2', 'A-01|3', 'A-01|4']);
  });

  test('another portal, postcode or locality is another stop', () {
    const base = 'ADDRESS:ES:31610:villava:Ulzama|7';
    expect(sameStopKey(base, 'ADDRESS:ES:31610:villava:Ulzama|9'), isFalse);
    expect(sameStopKey(base, 'ADDRESS:ES:31620:villava:Ulzama|7'), isFalse);
    expect(sameStopKey(base, 'ADDRESS:ES:31610:burlada:Ulzama|7'), isFalse);
    expect(sameStopKey(base, 'ADDRESS:ES:31610:villava:Mayor|7'), isFalse);
    expect(sameStopKey(base, 'ADDRESS:ES:31610:villava:Ulzarna|7'), isTrue);
    // 02/12/2026: the same address typed by hand with its street type.
    expect(sameStopKey(base, 'ADDRESS:ES:31610:villava:C Ulzama|7'), isTrue);
  });

  test('a new load starts its own numbering', () async {
    final store = WorkspaceStore(memoryOnly: true);
    await store.reserveStopCode(routeId: 'OCR-LOAD-1', stopKey: 'S:1', zone: 'A1');
    expect((await store.reserveStopCode(routeId: 'OCR-LOAD-2', stopKey: 'S:1', zone: 'A1')).code, 'A1-01');
  });

  testWidgets('the strip under the camera shows the ID and the slot', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SavedReadingStrip(
      operatorLabel: 'GLS', street: 'Calle Ulzama 23', zoneName: 'A1',
      placement: 'A1-07 · Delante izquierda',
    ))));
    expect(find.text('A1-07 · Delante izquierda'), findsOneWidget);
    expect(find.byKey(const ValueKey('saved-reading-placement')), findsOneWidget);
  });
}
