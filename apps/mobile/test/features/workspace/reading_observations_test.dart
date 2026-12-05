// RB-RUTA-041 (approved by Danny, 03/12/2026): observations noted on the
// «Leído» strip with a 48 dp note icon, only about the package.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/capture_assignment_database.dart';
import 'package:riderbiz_mobile/features/label_ocr/saved_reading_strip.dart';
import 'package:riderbiz_mobile/features/workspace/approved_ocr_capture.dart';
import 'package:riderbiz_mobile/features/workspace/parcel_observations.dart';
import 'package:riderbiz_mobile/features/workspace/parcel_workflow.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

CaptureParcel _parcel(String id) => CaptureParcel(
  id: id, loadId: 'load-1', zoneId: 'zone-1', zoneName: 'A',
  recipient: 'Destinatario de prueba', street: 'Calle Ulzama 23',
  countryCode: 'ES', postalCode: '31610', placeId: 'place-1', locality: 'Villava',
  province: null, visibleBrandId: 'gls', visibleBrandName: 'GLS',
  addressFingerprint: 'address-$id', capturedAt: DateTime.utc(2026, 12, 3),
);

void main() {
  test('a note taken while reading reaches the workday and its copy is removed', () async {
    final store = WorkspaceStore(memoryOnly: true);
    addTearDown(store.dispose);
    await store.setCaptureObservation('p1', ['bulky'], '  Caja larga  ');
    expect(preparationCaptureJobs(store, [_parcel('p1')]).single['observationTags'], ['bulky']);
    await importConfirmedCaptures(store, [_parcel('p1'), _parcel('p2')], 'load-1');
    final job = store.jobs.firstWhere((j) => j['captureId'] == 'p1');
    expect(job['observationTags'], ['bulky']);
    expect(job['observations'], 'Caja larga');
    expect(job['observationsEnabled'], isTrue);
    expect(store.jobs.firstWhere((j) => j['captureId'] == 'p2')['observationTags'], isNull);
    expect(store.captureObservation('p1'), isEmpty); // minimisation
    // Noted again after the import: the job takes it at once.
    await store.setCaptureObservation('p2', ['fragile'], '');
    expect(store.jobs.firstWhere((j) => j['captureId'] == 'p2')['observationTags'], ['fragile']);
  });

  test('text is cut to 60 characters and empty notes are removed', () async {
    final store = WorkspaceStore(memoryOnly: true);
    addTearDown(store.dispose);
    await store.setCaptureObservation('p1', const [], 'x' * 80);
    expect((store.captureObservation('p1')['observations'] as String).length, 60);
    await store.setCaptureObservation('p1', const [], '');
    expect(store.setup['captureObservations'], isEmpty);
  });

  test('a text that could hold a phone or an email is never read aloud', () {
    expect(speakableObservation('Caja larga, cuidado'), isTrue);
    expect(speakableObservation('llamar 600 123 456'), isFalse);
    expect(speakableObservation('600-123-456'), isFalse);
    expect(speakableObservation('ana@correo.es'), isFalse);
    expect(speakableObservation('Portal 12'), isTrue);
    expect(speakableObservation('  '), isFalse);
  });

  testWidgets('the «Leído» strip carries a 48 dp note icon; a tag saves in 2 taps', (tester) async {
    ({List<String> tags, String text})? result;
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(brightness: Brightness.dark),
      home: Scaffold(body: Center(child: Builder(builder: (context) => SavedReadingStrip(
        operatorLabel: 'GLS', street: 'Calle Ulzama 23', zoneName: 'A', placement: 'A-01',
        trailing: ParcelObservationButton(onPressed: () async {
          result = await showParcelObservationSheet(context);
        }),
      ))))));
    final icon = find.byKey(const ValueKey('reading-observations'));
    expect(tester.getSize(icon), const Size(48, 48));
    expect(find.text('Observaciones'), findsNothing); // icon, no text
    expect(find.bySemanticsLabel('Observaciones del paquete'), findsOneWidget);
    await tester.tap(icon);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('observation-tag-bulky')));
    await tester.pumpAndSettle();
    expect(result?.tags, ['bulky']);
    expect(find.text('Observaciones del paquete'), findsNothing); // closed by itself
    expect(tester.takeException(), isNull);
  });

  testWidgets('the route card shows what was noted while reading, open', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(),
      home: Scaffold(body: ListView(children: [ParcelActionCard(
        job: {'id': 5, 'kind': 'delivery', 'status': 'pending', 'address': 'Calle Ulzama 23',
          'zone': 'A', 'observationTags': ['bulky'], 'observations': 'Caja larga', 'observationsEnabled': true},
        observations: const Text('editor'),
        onResult: (_, _) async => true, onHandled: () {})]))));
    await tester.pumpAndSettle();
    expect(find.text('Voluminoso · Caja larga'), findsOneWidget);
    expect(find.text('Frágil'), findsNothing); // only what was chosen
    expect(tester.widget<Text>(find.text('Voluminoso · Caja larga')).style?.fontSize, 17);
  });
}
