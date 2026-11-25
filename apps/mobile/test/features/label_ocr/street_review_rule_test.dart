import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe.dart';
import 'package:riderbiz_mobile/features/label_ocr/real_label_probe_session.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';
import 'package:riderbiz_mobile/features/postal/address_pattern.dart';
import 'package:riderbiz_mobile/features/postal/postal_navarra_catalog.dart';
import 'package:riderbiz_mobile/features/postal/postal_route_context.dart';
import 'package:riderbiz_mobile/features/label_ocr/street_fix_dialog.dart';
import 'package:riderbiz_mobile/real_label_probe_main.dart';

RealLabelProbeSnapshot _read(String street, String brand) => RealLabelProbeSnapshot(
  RealLabelProbeParser.parse('PERSONA DE PRUEBA\n$street\n31610 Villava', recipientBlock: true,
      postalCatalog: riderbizNavarraPostalCatalog, countryCode: 'ES'),
  true, 10, 400, operatorRepeated: true,
  operatorEvidence: OperatorEvidenceResolver.resolve(text: brand, visualBrands: const []));

void main() {
  test('a street without name or portal is detected for every carrier and never saved alone', () {
    for (final brand in ['DHL', 'GLS', 'SEUR', 'CTT EXPRESS', 'CORREOS EXPRESS', 'MRW', 'NACEX', 'UPS']) {
      final bad = _read('Villava D 01º-D', brand);
      expect(bad.invalidStreet, isTrue, reason: brand);
      expect(bad.accepted, isFalse, reason: brand);
      expect(bad.completionFields.first, 'DIRECCION', reason: brand);
      final good = _read('Calle Mayor 7 01º-D', brand);
      expect(good.invalidStreet, isFalse, reason: brand);
      expect(good.accepted, isTrue, reason: brand);
    }
  });

  test('a wrong street with no recipient name read still opens «Corrige dirección» alone (RB-OCR-039)', () {
    final noName = RealLabelProbeSnapshot(
      RealLabelProbeParser.parse('Villava D 01º-D\n31610 Villava', recipientBlock: true,
          postalCatalog: riderbizNavarraPostalCatalog, countryCode: 'ES'),
      true, 10, 400, operatorRepeated: true,
      operatorEvidence: OperatorEvidenceResolver.resolve(text: 'DHL', visualBrands: const []));
    expect(noName.invalidStreet, isTrue);
    expect(noName.completionFields, ['DIRECCION']);
  });

  test('a street the map does not know opens «Corrige dirección» during the reading', () {
    final read = _read('Calle Mayr 7 01º-D', 'GLS');
    expect(read.accepted, isTrue);
    final notFound = read.withStreetNotFound();
    expect(notFound.completionFields, ['DIRECCION']);
    final fixed = notFound.complete({'DIRECCION': 'Calle Mayor 7 01º-D'}, riderbizNavarraPostalCatalog,
        PostalRouteContext(countryCode: 'ES'));
    expect(fixed.draft.fields['DIRECCION'], 'Calle Mayor 7 01º-D');
    expect(fixed.streetNotFound, isFalse);
    expect(fixed.accepted, isTrue);
  });

  test('a frame the map verified gives its address to the current reading of the same label', () {
    final verified = _read('Calle Mayor 7 01º-D', 'GLS');
    final current = _read('Calle Mayr 7 01º-D', 'DHL');
    final saved = current.confirmedByMapWith(verified);
    expect(saved.draft.fields['DIRECCION'], 'Calle Mayor 7 01º-D');
    expect(saved.operatorEvidence.brand?.id, 'dhl'); // current operator evidence kept
    expect(saved.confirmed, isTrue);
  });

  test('the correction must contain street and portal before it is accepted', () {
    final bad = _read('Villava D 01º-D', 'DHL');
    final route = PostalRouteContext(countryCode: 'ES');
    expect(() => bad.complete({'DIRECCION': 'Villava'}, riderbizNavarraPostalCatalog, route),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', RealLabelProbeSnapshot.streetMessage)));
    final fixed = bad.complete({'DIRECCION': 'Calle Mayor 7, 1º D'}, riderbizNavarraPostalCatalog, route);
    expect(fixed.accepted, isTrue);
    expect(fixed.draft.fields['DIRECCION'], 'Calle Mayor 7, 1º D');
  });

  test('street review rule', () {
    expect(streetNeedsReview('Villava D 01º-D', 'Villava'), isTrue);
    expect(streetNeedsReview('Villava 7', 'Villava'), isTrue);
    expect(streetNeedsReview('Calle Mayor', 'Villava'), isTrue);
    expect(streetNeedsReview('Calle Mayor 7 01°-D', 'Villava'), isFalse);
    expect(streetNeedsReview('Avenida de Bayona 30, 2º izda', 'Pamplona'), isFalse);
  });

  testWidgets('the alert shows the text read on the label and lets the rider correct it', (tester) async {
    final bad = _read('Villava D 01º-D', 'GLS');
    RealLabelProbeSnapshot? result;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => TextButton(
      onPressed: () async {
        result = await showDialog<RealLabelProbeSnapshot>(context: context, builder: (_) =>
            CaptureCompletionDialog(capture: bad, catalog: riderbizNavarraPostalCatalog,
                route: PostalRouteContext(countryCode: 'ES')));
      },
      child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Revisar dirección'), findsOneWidget);
    expect(find.textContaining('«Villava D 01º-D»'), findsOneWidget);
    expect(find.textContaining('Error en la etiqueta, no en la lectura'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('DIRECCION')), 'Calle Mayor 7, 1º D');
    await tester.tap(find.text('Confirmar lectura'));
    await tester.pumpAndSettle();
    expect(result?.accepted, isTrue);
  });

  testWidgets('«Falta la calle»: keyboard open, cursor before the printed floor, one tap street, done confirms', (tester) async {
    final bad = _read('Villava D 01º-D', 'DHL');
    final street = riderbizNavarraPostalCatalog.lookup('ES', '31610').expand((p) => p.streetNames)
        .firstWhere((s) => s.startsWith('CALLE ') && s.length > 10);
    RealLabelProbeSnapshot? result;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => TextButton(
      onPressed: () async {
        result = await showDialog<RealLabelProbeSnapshot>(context: context, builder: (_) =>
            StreetFixDialog(capture: bad, catalog: riderbizNavarraPostalCatalog,
                route: PostalRouteContext(countryCode: 'ES')));
      },
      child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Corrige dirección'), findsOneWidget);
    expect(find.text('Etiqueta: «Villava D 01º-D»'), findsOneWidget);
    final field = tester.widget<TextField>(find.byKey(const Key('street-fix-field')));
    expect(field.autofocus, isTrue);
    expect(field.controller!.text, ' D 01º-D');
    expect(field.controller!.selection.baseOffset, 0);
    // Typing part of the street offers it from the official list of the postcode.
    final word = street.split(' ')[1];
    // Typing at the cursor, before the floor/door the rider keeps.
    final typed = word.substring(0, 4);
    final editing = tester.widget<TextField>(find.byKey(const Key('street-fix-field'))).controller!;
    editing.value = TextEditingValue(text: '$typed D 01º-D', selection: TextSelection.collapsed(offset: typed.length));
    await tester.pump();
    final chip = find.byType(ActionChip);
    expect(chip, findsWidgets);
    await tester.tap(chip.first);
    await tester.pump();
    final picked = tester.widget<TextField>(find.byKey(const Key('street-fix-field'))).controller!;
    expect(picked.text, endsWith('  D 01º-D'));
    // Without a portal the keyboard's done keeps the window open with a short hint.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('Falta el número de portal.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('street-fix-field')), picked.text.replaceFirst('  ', ' 7 '));
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(result?.accepted, isTrue);
    expect(result!.draft.fields['DIRECCION'], endsWith(' 7 D 01º-D'));
  });

  testWidgets('a likely correction is offered first with one-tap Confirmar; typing stays available', (tester) async {
    final bad = _read('Villava D 01º-D', 'DHL');
    RealLabelProbeSnapshot? result;
    Future<void> open() async {
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => TextButton(
        onPressed: () async {
          result = await showDialog<RealLabelProbeSnapshot>(context: context, builder: (_) =>
              StreetFixDialog(capture: bad, catalog: riderbizNavarraPostalCatalog,
                  route: PostalRouteContext(countryCode: 'ES'), proposals: const ['Calle Mayor 7 D 01º-D']));
        },
        child: const Text('open')))));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }
    await open();
    // No field and no list of streets until the rider chooses to type.
    expect(find.byKey(const Key('street-fix-field')), findsNothing);
    expect(find.byType(ActionChip), findsNothing);
    await tester.tap(find.byKey(const Key('street-fix-proposal-0')));
    await tester.pumpAndSettle();
    expect(result?.draft.fields['DIRECCION'], 'Calle Mayor 7 D 01º-D');
    result = null;
    await open();
    await tester.tap(find.byKey(const Key('street-fix-manual')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('street-fix-field')), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);
  });

  test('a confirmed correction is remembered for the same printed label and postcode only', () async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    final memory = StreetCorrectionMemory();
    expect(await memory.lookup('31610', 'Villava D 01º-D'), isNull);
    await memory.remember('31610', 'Villava D 01º-D', 'Calle Mayor 7 D 01º-D');
    expect(await memory.lookup('31610', 'VILLAVA D 01º-D'), 'Calle Mayor 7 D 01º-D');
    expect(await memory.lookup('31600', 'Villava D 01º-D'), isNull);
    // ADR-003: nothing survives the workday.
    memory.clock = () => DateTime.now().add(const Duration(days: 1));
    expect(await memory.lookup('31610', 'Villava D 01º-D'), isNull);
  });

  testWidgets('a street the map does not know: the wrong street is never written back, only the floor', (tester) async {
    final notFound = _read('Calle Mayr 7 01º-D', 'GLS').withStreetNotFound();
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => TextButton(
      onPressed: () => showDialog<RealLabelProbeSnapshot>(context: context, builder: (_) =>
          StreetFixDialog(capture: notFound, catalog: riderbizNavarraPostalCatalog,
              route: PostalRouteContext(countryCode: 'ES'))),
      child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byKey(const Key('street-fix-field'))).controller!;
    expect(field.text, ' 01º-D');
    expect(field.text, isNot(contains('Mayr')));
  });

  testWidgets('text the rider deleted is never written back when a suggestion is chosen', (tester) async {
    final bad = _read('Villava D 01º-D', 'DHL');
    final street = riderbizNavarraPostalCatalog.lookup('ES', '31610').expand((p) => p.streetNames)
        .firstWhere((s) => s.startsWith('CALLE ') && s.length > 10);
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => TextButton(
      onPressed: () => showDialog<RealLabelProbeSnapshot>(context: context, builder: (_) =>
          StreetFixDialog(capture: bad, catalog: riderbizNavarraPostalCatalog,
              route: PostalRouteContext(countryCode: 'ES'))),
      child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // The rider deletes everything and types part of the street.
    await tester.enterText(find.byKey(const Key('street-fix-field')), street.split(' ')[1].substring(0, 4));
    await tester.pump();
    await tester.tap(find.byType(ActionChip).first);
    await tester.pump();
    final text = tester.widget<TextField>(find.byKey(const Key('street-fix-field'))).controller!.text;
    expect(text, isNot(contains('01º-D')));
    expect(text, isNot(contains('Villava')));
  });
}
