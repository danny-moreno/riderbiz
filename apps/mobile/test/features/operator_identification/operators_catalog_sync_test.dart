import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/capture_assignment/capture_assignment_controller.dart';
import 'package:riderbiz_mobile/features/operator_identification/carrier_directory.dart';
import 'package:riderbiz_mobile/features/operator_identification/operator_evidence.dart';
import 'package:riderbiz_mobile/features/workspace/workday_summary.dart';

void main() {
  final doc = jsonDecode(File('tool/operators/operadoras_espana.json').readAsStringSync())
      as Map<String, dynamic>;

  test('the app catalog is exactly the one in the single operators list', () {
    final listed = [
      for (final b in (doc['appBrands'] as List).cast<Map<String, dynamic>>())
        (b['id'], b['label'], b['textPattern'], b['commerce'], b['lastMile']),
    ];
    final app = [for (final b in visibleOperatorBrands) (b.id, b.name, b.textPattern, b.commerce, b.lastMile)];
    expect(app, listed);
    final entries = (doc['entries'] as List).cast<Map<String, dynamic>>();
    // Every recognised brand comes from a listed carrier; shippers never map to a brand.
    final linked = {for (final e in entries) if (e['appBrand'] != null) e['appBrand']};
    expect(linked, containsAll(visibleOperatorBrands.map((b) => b.id).where((id) => id != 'dhl' && id != 'correos')));
    for (final e in entries.where((e) => e['kind'] == 'shipper')) {
      expect(e['appBrand'], isNull, reason: '${e['name']} is not a carrier');
    }
  });

  test('a shipper on the label never becomes the operator; the printed carrier does', () {
    expect(OperatorEvidenceResolver.textBrands('LOGISFASHION\nGLS'), {'gls'});
    expect(OperatorEvidenceResolver.textBrands('LOGISFASHION'), isEmpty);
    expect(OperatorEvidenceResolver.textBrands('SENDCLOUD\nNACEX'), {'nacex'});
    expect(OperatorEvidenceResolver.textBrands('MONDIAL RELAY'), {'mondial_relay'});
    // Exact printed name only, never similarity.
    expect(OperatorEvidenceResolver.textBrands('NACEXA PAACKS'), isEmpty);
    expect(OperatorEvidenceResolver.textBrands('CORREOS EXPRESS'), {'correos_express'});
    expect(OperatorEvidenceResolver.textBrands('CORREOS'), {'correos'});
  });

  test('the operator name autocomplete offers only carriers of the single list', () {
    final entries = (doc['entries'] as List).cast<Map<String, dynamic>>();
    final carriers = <String>[
      for (final e in entries) if (e['kind'] == 'carrier' && e['lastMile'] == null) e['name'] as String];
    expect(spanishCarrierNames, carriers.toSet().toList());
    expect(carrierSuggestions(''), isEmpty);
    expect(carrierSuggestions('na'), contains('NACEX'));
    expect(carrierSuggestions('gl'), ['GLS']);
    expect(carrierSuggestions('GLS'), isEmpty); // already a listed carrier
    expect(carrierSuggestions('logis'), isNot(contains('Logisfashion')));
    expect(carrierSuggestions('send'), isEmpty);
    expect(carrierSuggestions('corr'), ['Correos', 'Correos Express']);
    expect(carrierSuggestions('dhl').length, lessThanOrEqualTo(4));
    // Only last-mile operators can be added.
    expect(carrierSuggestions('cai'), isEmpty);
    expect(carrierSuggestions('dpd'), isEmpty);
    expect(carrierSuggestions('mondial'), isEmpty);
    expect(carrierSuggestions('tnt'), isEmpty);
  });

  test('RiderBiz works only with last-mile operators', () {
    OperatorEvidence read(String t) => OperatorEvidenceResolver.resolve(text: t, visualBrands: const []);
    expect(read('CAI NIAO').brand?.id, 'ecoscooting');
    expect(read('CAI NIAO\nECO SCOOTING').brand?.id, 'ecoscooting');
    expect(read('DPD').brand?.id, 'seur');
    expect(read('DPD\nSEUR').conflict, isFalse);
    // RB-OPS-001-A: Mondial Relay delivers in Spain as InPost; TNT is FedEx.
    expect(read('MONDIAL RELAY').brand?.id, 'inpost');
    expect(read('MONDIAL RELAY\nINPOST').conflict, isFalse);
    expect(read('TNT').brand?.id, 'fedex');
    expect(read('TNT\nGLS').conflict, isTrue);
    expect(read('LOGISFASHION\nOTV_GLS').brand?.id, 'gls');
    // Logisfashion is a warehouse (3PL): GLS only when GLS is printed.
    expect(read('ORIGEN: LOGISFASHION - Fontanar\nOTV_SEUR').label, 'SEUR (Logisfashion)');
    expect(read('ORIGEN: LOGISFASHION - Fontanar\nOTV_GLS').label, 'GLS (Logisfashion)');
    expect(read('ORIGEN: LOGISFASHION - Fontanar').brand, isNull);
    expect(read('GLS\nSEUR').conflict, isTrue);
    // DHL: two last-mile networks with their own tariffs under one printed brand.
    for (final name in ['DHL Parcel', 'DHL Express', 'DHL eCommerce', 'DHL']) {
      expect(CaptureAssignmentController.sameCarrier(name, 'dhl'), isTrue, reason: name);
    }
    expect(CaptureAssignmentController.sameCarrier('Correos Express', 'correos'), isFalse);
    expect(CaptureAssignmentController.sameCarrier('GLS', 'dhl'), isFalse);
  });

  test('the chosen operator is used only when no carrier is visible, and is marked as chosen', () {
    final chosen = OperatorEvidence.fromSelected('Correos Express');
    expect(chosen?.brand?.id, 'correos_express');
    expect(chosen?.label, 'Correos Express · elegido');
    expect(OperatorEvidence.fromSelected('DHL Parcel')?.brand?.id, 'dhl');
    expect(OperatorEvidence.fromSelected('Amazon')?.brand?.id, 'amazon');
    expect(OperatorEvidence.fromSelected('Cainiao'), isNull); // not a last-mile operator
    expect(OperatorEvidence.fromSelected('Mi operador'), isNull);
  });

  test('the origin is shown beside the last-mile operator, never counted as one', () {
    OperatorEvidence read(String t) => OperatorEvidenceResolver.resolve(text: t, visualBrands: const []);
    expect(read('GLS\nLogisfashion').label, 'GLS (Logisfashion)');
    expect(read('Cainiao\nEcoscooting').label, 'Ecoscooting (Cainiao)');
    expect(read('CAI NIAO').label, 'Ecoscooting (Cainiao)');
    // Cainiao's own marks on an Ecoscooting label: its LP tracking number or «Claim weight».
    expect(read('ECO SCOOTING\nLP88154041870362154').label, 'Ecoscooting (Cainiao)');
    expect(read('ECO SCOOTING\nClaim weight:1.012kg').label, 'Ecoscooting (Cainiao)');
    // Another last-mile operator with a Cainiao parcel: that operator, Cainiao as origin.
    expect(read('CORREOS EXPRESS\nLP00123456789012').label, 'Correos Express (Cainiao)');
    expect(read('CORREOS EXPRESS\nLP00123456789012').conflict, isFalse);
    expect(read('DPD').label, 'SEUR (DPD)');
    expect(read('Mondial Relay').label, 'InPost (Mondial Relay)');
    expect(read('TNT').label, 'FedEx (TNT)');
    expect(read('GLS').label, 'GLS');
    expect(read('Logisfashion').brand, isNull);
    // Every origin brand is a shipper of the single list.
    final shippers = {for (final e in (doc['entries'] as List).cast<Map<String, dynamic>>())
      if (e['kind'] == 'shipper') e['name']};
    expect(shippers, containsAll(visibleOriginBrands.map((b) => b.name)));
    expect(WorkdaySummary.viaCounts([
      {'visibleBrand': 'GLS (Logisfashion)'}, {'visibleBrand': 'GLS (Logisfashion)'},
      {'visibleBrand': 'GLS'}, {'kind': 'pickup'},
    ]), {'GLS (Logisfashion)': 2});
  });
}
