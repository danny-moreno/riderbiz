import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';
import 'package:riderbiz_mobile/features/workspace/next_stop_sheet.dart';
import 'package:riderbiz_mobile/features/workspace/stop_position_screen.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

Map<String, Object> _row(String road, String house, String cp, String locality,
        {double lat = 42.8, double lon = -1.6}) =>
    {'road': road, 'house': house, 'cp': cp, 'locality': locality, 'country': 'ES', 'lat': lat, 'lon': lon};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const read = (address: 'Calle Mayur 12, 1D', cp: '31600', locality: 'Burlada');

  test('the read postcode is the anchor: only its portals with the same number are offered', () {
    final candidates = nearestStopCandidates(read, 'ES', [
      _row('Calle Mayor', '12', '31610', 'Villava', lat: 42.83), // other postcode: never offered
      _row('Calle Mayor', '12', '31600', 'Burlada'),
      _row('Calle Mayor', '14', '31600', 'Burlada'), // other portal: never offered
      _row('Avenida de la Estación', '12', '31600', 'Burlada'), // unrelated street
      _row('Calle Mayor', '12', '31600', 'Burlada'), // duplicate
      _row('Calle Mayor', '12', '31600', 'Pamplona'), // not a locality of this postcode
      {'road': 'Calle Mayor', 'house': '12', 'cp': '31600', 'locality': 'Burlada', 'country': 'FR',
        'lat': 42.8, 'lon': -1.6},
    ], localities: {'BURLADA'}, streetList: {'CALLE MAYOR'});
    expect(candidates, hasLength(1));
    expect(candidates.single.address, 'Calle Mayor 12, 1D');
    expect(candidates.single.cp, '31600');
    expect(candidates.single.sameLocality, isTrue);
    expect(candidates.single.inStreetList, isTrue);
  });

  test('without a readable portal number nothing is proposed', () {
    expect(nearestStopCandidates((address: 'Calle Mayur', cp: '31600', locality: 'Burlada'), 'ES',
        [_row('Calle Mayor', '12', '31600', 'Burlada')]), isEmpty);
  });

  test('the official street list proposes close spellings for the same postcode, never the read one', () {
    final place = riderbizNavarraPostalCatalog.places.firstWhere((p) =>
        p.streetNames.any((s) => s.length > 12 && RegExp(r'^CALLE [A-Z]+$').hasMatch(s)));
    final name = place.streetNames.firstWhere((s) => s.length > 12 && RegExp(r'^CALLE [A-Z]+$').hasMatch(s));
    final i = name.length - 3;
    final misread = '${name.substring(0, i)}${name[i] == 'Q' ? 'O' : 'Q'}${name.substring(i + 1)}';
    expect(nearbyCatalogStreets(misread, place.postalCode, limit: 5).map((s) => s.street), contains(name));
    expect(nearbyCatalogStreets(name, place.postalCode, limit: 5).map((s) => s.street), isNot(contains(name)));
  });

  test('the search starts from the postcode: every map query keeps the read postcode', () async {
    final locality = riderbizNavarraPostalCatalog.lookup('ES', '31600').first.locality;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('riderbiz/stop-address');
    final queries = <Map>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      queries.add(call.arguments as Map);
      return [_row('Calle Mayor', '12', '31600', locality), _row('Calle Mayor', '12', '31610', 'Villava')];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final candidates = await findStopCandidates((address: 'Calle Mayur 12, 1D', cp: '31600', locality: locality), 'ES');
    expect(queries.map((q) => q['address']), contains('Calle Mayur 12'));
    expect(queries.every((q) => q['cp'] == '31600'), isTrue);
    expect(candidates.single.address, 'Calle Mayor 12, 1D');
    expect(candidates.single.cp, '31600');
  });

  testWidgets('the notice confirms only the chosen alternative or opens the manual editor', (tester) async {
    StopNotFoundChoice? choice;
    var closed = false;
    final candidates = nearestStopCandidates(read, 'ES', [
      _row('Calle Mayor', '12', '31600', 'Burlada'),
      _row('Calle Mayor', '12', '31600', 'Villava'),
    ]);
    Future<void> open() async {
      closed = false;
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(), home: Builder(builder: (context) => TextButton(
      onPressed: () async {
        choice = await showDialog<StopNotFoundChoice>(context: context,
            builder: (_) => StopNotFoundDialog(read: read, candidates: candidates));
        closed = true;
      },
      child: const Text('open')))));
    await open();
    expect(find.text('No se encuentra esta dirección'), findsOneWidget);
    expect(find.text('Calle Mayur 12, 1D'), findsOneWidget);
    expect(find.text('Confirmar'), findsNWidgets(2));
    expect(find.textContaining('otra localidad del mismo CP'), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget); // one dominant action
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const Key('stop-candidate-1')));
    await tester.tap(find.byKey(const Key('stop-candidate-1')));
    await tester.pumpAndSettle();
    expect(closed, isTrue);
    expect(choice?.candidate?.locality, 'Villava');
    await open();
    await tester.ensureVisible(find.byKey(const Key('stop-candidate-manual')));
    await tester.tap(find.byKey(const Key('stop-candidate-manual')));
    await tester.pumpAndSettle();
    expect(choice?.candidate, isNull);
    expect(choice?.manual, isTrue);
    await open();
    await tester.ensureVisible(find.text('Ahora no'));
    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();
    expect(choice, isNull);
  });

  test('RiderBiz corrects by itself only one clear candidate; anything else goes to the notice', () {
    List<StopCandidate> found(List<Map<String, Object>> rows, {Set<String> list = const {}}) =>
        nearestStopCandidates(read, 'ES', rows, localities: {'BURLADA'}, streetList: list);
    final clear = found([_row('Calle Mayor', '12', '31600', 'Burlada')], list: {'CALLE MAYOR'});
    expect(automaticStopCorrection(clear, streetListCovers: true)?.address, 'Calle Mayor 12, 1D');
    // Covered postcode but the street is not in the official list: ask.
    expect(automaticStopCorrection(found([_row('Calle Mayor', '12', '31600', 'Burlada')]),
        streetListCovers: true), isNull);
    // Two possible streets: ask.
    expect(automaticStopCorrection(found([_row('Calle Mayor', '12', '31600', 'Burlada'),
        _row('Calle Mayar', '12', '31600', 'Burlada')], list: {'CALLE MAYOR', 'CALLE MAYAR'}),
        streetListCovers: true), isNull);
    // More than two letters away: ask.
    expect(automaticStopCorrection(nearestStopCandidates((address: 'Calle Mxyuz 12', cp: '31600', locality: 'Burlada'),
        'ES', [_row('Calle Mayor', '12', '31600', 'Burlada')], streetList: {'CALLE MAYOR'}),
        streetListCovers: true), isNull);
    expect(automaticStopCorrection(const [], streetListCovers: false), isNull);
  });

  test('an automatic correction stays marked, can be kept, or undone once and never re-applied', () async {
    final store = WorkspaceStore(memoryOnly: true);
    addTearDown(store.dispose);
    await store.saveJobs([
      {'id': 1, 'stop': 's', 'status': 'pending', 'address': 'Calle Mayur 12', 'cp': '31600', 'locality': 'Burlada'},
      {'id': 2, 'stop': 't', 'status': 'pending', 'address': 'Calle Mayur 12', 'cp': '31600', 'locality': 'Burlada'},
    ]);
    Future<void> correct(String stop) => store.autoCorrectStopAddress(store.workdayId, stop,
        fromAddress: 'Calle Mayur 12', fromCp: '31600', fromLocality: 'Burlada', address: 'Calle Mayor 12',
        cp: '31600', locality: 'Burlada', country: 'ES', latitude: 42.8, longitude: -1.6);
    await correct('s');
    final job = store.jobs.first;
    expect(job['address'], 'Calle Mayor 12');
    expect(job['coordinatesVerified'], true);
    expect(job['addressAutoCorrected'], true);
    expect(job['coordinateSource'], 'auto_corrected_address');
    expect((job['addressBeforeCorrection'] as Map)['address'], 'Calle Mayur 12');
    await store.undoStopAutoCorrection(store.workdayId, 's');
    final undone = store.jobs.first;
    expect(undone['address'], 'Calle Mayur 12');
    expect(undone['coordinatesVerified'], false);
    expect(undone.containsKey('lat'), isFalse);
    expect(undone['autoCorrectionDeclined'], true);
    await correct('t');
    await store.acceptStopAutoCorrection(store.workdayId, 't');
    final kept = store.jobs.last;
    expect(kept['addressAutoCorrected'], isNull);
    expect(kept['addressReviewed'], true);
    expect(kept['coordinateSource'], 'auto_corrected_address');
  });

  test('the review highlights only the letters RiderBiz changed', () {
    final span = correctionDiff('Calle Mayur 12', 'Calle Mayor 12', null, Colors.yellow);
    final parts = span.children!.cast<TextSpan>();
    expect(parts.map((p) => p.text).join(), 'Calle Mayor 12');
    expect(parts.where((p) => p.style?.backgroundColor != null).single.text, 'o');
    expect(correctionDiff('Calle Mayor 12', 'Calle Mayor 12', null, Colors.yellow).children!
        .cast<TextSpan>().any((p) => p.style?.backgroundColor != null), isFalse);
  });

  test('addresses follow street, portal and floor with commas, spaces or dots as separators', () {
    ({String name, String portal, String floor}) p(String a) => addressPattern(a);
    expect(p('Calle Mayor 12, 3º B'), (name: 'Calle Mayor', portal: '12', floor: '3º B'));
    expect(p('Calle Mayor 12 3 B'), (name: 'Calle Mayor', portal: '12', floor: '3 B'));
    expect(p('Calle Mayor, 12, 3B'), (name: 'Calle Mayor', portal: '12', floor: '3B'));
    expect(p('Calle Mayor 12'), (name: 'Calle Mayor', portal: '12', floor: ''));
    expect(p('Calle 2 de Mayo 5 1A'), (name: 'Calle 2 de Mayo', portal: '5', floor: '1A'));
    expect(p('Avenida de Bayona 30, 2º izda'), (name: 'Avenida de Bayona', portal: '30', floor: '2º izda'));
    expect(p('CALLE MAYOR 12 · PISO 2 PUERTA B'), (name: 'CALLE MAYOR', portal: '12', floor: 'PISO 2 PUERTA B'));
    expect(p('Calle Mayor 12 bajo dcha'), (name: 'Calle Mayor', portal: '12', floor: 'bajo dcha'));
    expect(p('Calle Mayor').portal, '');
    // The floor never reaches the map lookup or the match.
    expect(splitStopStreet('Calle Mayor 12 3 B').house, '12');
    expect(matchReviewedStop('Calle Mayor 12 3 B', '31610', 'Villava', 'ES', [
      {'country': 'ES', 'cp': '31610', 'locality': 'Villava', 'road': 'Calle Mayor', 'house': '12',
        'lat': 42.81, 'lon': -1.61}])?.latitude, 42.81);
  });

  test('a confirmed address matches the map despite «de», abbreviations or the other official locality name', () {
    Map<String, Object> r(String road, String locality) => {'country': 'ES', 'cp': '31610', 'locality': locality,
        'road': road, 'house': '7', 'lat': 42.81, 'lon': -1.61};
    final names = riderbizNavarraPostalCatalog.lookup('ES', '31610').expand((p) => [p.locality, ...p.aliases]).toList();
    expect(matchReviewedStop('C/ Mayor 7, 1D', '31610', names.first, 'ES', [r('Calle de Mayor', names.first)])?.latitude, 42.81);
    expect(matchReviewedStop('Calle Mayor 7', '31610', names.first, 'ES', [r('Calle Mayor', names.last)])?.latitude, 42.81);
    expect(matchReviewedStop('Calle Mayor 7', '31610', names.first, 'ES', [r('Plaza Mayor', names.first)]), isNull);
    expect(matchReviewedStop('Calle Mayor 7', '31610', names.first, 'ES', [r('Calle Mayor', 'Otra')]), isNull);
    expect(canonicalStreet('Avda. de la Paz 3'), 'AVENIDA PAZ 3');
  });

  test('a map result without postcode counts by its locality; a known street without portals gives the street position', () {
    final names = riderbizNavarraPostalCatalog.lookup('ES', '31610').expand((p) => [p.locality, ...p.aliases]).toList();
    Map<String, Object> r(String house, String cp) => {'country': 'ES', 'cp': cp, 'locality': names.first,
        'road': 'Calle Mayor', 'house': house, 'lat': 42.81, 'lon': -1.61};
    final lines = <String>[];
    expect(matchReviewedStop('Calle Mayor 7, 1D', '31610', names.first, 'ES', [r('7', '')], diagnostic: lines.add)?.latitude, 42.81);
    expect(lines.single, contains('portal_match=1'));
    expect(matchReviewedStop('Calle Mayor 7', '31610', names.first, 'ES', [r('', '31610')])?.latitude, 42.81);
    // A portal position always wins over the street position.
    expect(matchReviewedStop('Calle Mayor 7', '31610', names.first, 'ES',
        [r('', '31610'), {...r('7', '31610'), 'lat': 42.82}])?.latitude, 42.82);
    expect(matchReviewedStop('Calle Mayor 7', '31610', names.first, 'ES', [r('9', '31610')]), isNull);
  });

  test('a street confirmed without its type («Mayor 7, 01º D») matches the map\'s «Calle Mayor 7»', () {
    final names = riderbizNavarraPostalCatalog.lookup('ES', '31610').expand((p) => [p.locality, ...p.aliases]).toList();
    final row = {'country': 'ES', 'cp': '31610', 'locality': names.first, 'road': 'Calle Mayor', 'house': '7',
        'lat': 42.81, 'lon': -1.61};
    final lines = <String>[];
    expect(matchReviewedStop('Mayor 7, 01º D', '31610', names.join(' / '), 'ES', [row], diagnostic: lines.add)?.latitude, 42.81);
    expect(lines.single, contains('road_ok=1'));
    expect(sameStreet('Mayor 7', 'Calle Mayor 7'), isTrue);
    expect(sameStreet('Plaza Mayor 7', 'Calle Mayor 7'), isFalse);
    expect(sameStreet('Mayor 9', 'Calle Mayor 7'), isFalse);
  });

  test('a street-level position stays marked as approximate on the stop', () async {
    final names = riderbizNavarraPostalCatalog.lookup('ES', '31610').expand((p) => [p.locality, ...p.aliases]).toList();
    var approximate = false;
    matchReviewedStop('Calle Mayor 7', '31610', names.first, 'ES', [{'country': 'ES', 'cp': '31610',
        'locality': names.first, 'road': 'Calle Mayor', 'house': '', 'lat': 42.81, 'lon': -1.61}],
        onApproximate: (v) => approximate = v);
    expect(approximate, isTrue);
    final store = WorkspaceStore(memoryOnly: true);
    addTearDown(store.dispose);
    await store.saveJobs([{'id': 1, 'stop': 's', 'status': 'pending', 'address': 'Calle Mayor 7', 'cp': '31610',
        'locality': names.first}]);
    await store.locateStopAddress(store.workdayId, 's', address: 'Calle Mayor 7', cp: '31610', locality: names.first,
        country: 'ES', latitude: 42.81, longitude: -1.61, approximate: true);
    expect(store.jobs.single['positionApproximate'], isTrue);
    expect(store.jobs.single['coordinateSource'], 'street_level_address_lookup');
    expect(NextStopSummary.operationFor(store.jobs), endsWith('· posición aproximada'));
  });
}
