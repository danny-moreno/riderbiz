// RB-PUNTO-001 (approved by Danny, 02/12/2026): delivery at a pickup point of
// the operator's network. Network names only; no point location is stored.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/operator_identification/pickup_networks.dart';
import 'package:riderbiz_mobile/features/operator_settings/pickup_network_switch.dart';
import 'package:riderbiz_mobile/features/workspace/parcel_workflow.dart';
import 'package:riderbiz_mobile/features/workspace/workday_summary.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';
import 'package:riderbiz_mobile/theme/riderbiz_theme.dart';

Map<String, dynamic> _job(int id, {String status = 'pending', String kind = 'delivery'}) => {
  'id': id, 'kind': kind, 'status': status, 'stop': 'S$id', 'zone': 'A',
  'address': 'Calle ficticia $id', 'carrierName': 'GLS', 'resolved': false,
  'rescheduleKey': 'K$id',
};

void main() {
  test('the networks are exactly the pickupNetwork of the single operators list', () {
    final doc = jsonDecode(File('tool/operators/operadoras_espana.json').readAsStringSync()) as Map;
    final listed = {
      for (final e in (doc['entries'] as List).cast<Map>())
        if (e['pickupNetwork'] case final Map n) e['id']: (n['name'], n['button']),
    };
    expect({for (final e in pickupNetworksByCarrier.entries) e.key: (e.value.name, e.value.button)}, listed);
    for (final e in (doc['entries'] as List).cast<Map>()) {
      if (e['pickupNetwork'] case final Map n) {
        expect(e['kind'], 'carrier');
        expect('${n['source']}', startsWith('https://'));
        // Never a location: only the network name and its source.
        expect(n.keys.toSet(), {'name', 'button', 'source', 'checked'});
      }
    }
    // PaKeterías is excluded until there is information about it (Danny, 02/12/2026).
    expect(jsonEncode(doc['entries']).toLowerCase(), isNot(contains('paketer')));
  });

  test('operator names map to their network; operators without one get none', () {
    expect(pickupNetworkFor('GLS')?.button, 'ParcelShop');
    expect(pickupNetworkFor('GLS (Logisfashion)')?.id, 'gls');
    expect(pickupNetworkFor('InPost')?.name, 'InPost Punto Pack y Lockers');
    expect(pickupNetworkFor('InPost Spain')?.id, 'inpost');
    expect(pickupNetworkFor('Correos')?.button, 'Oficina o CityPaq');
    expect(pickupNetworkFor('Correos Express')?.name, 'Paq Punto');
    expect(pickupNetworkFor('CTT Express')?.name, 'Collectt Express');
    expect(pickupNetworkFor('DHL Parcel')?.id, pickupNetworkFor('DHL Express')?.id);
    expect(pickupNetworkFor('DPD')?.id, 'seur');
    expect(pickupNetworkFor('Citibox / Celeritas')?.name, 'Punto Celeritas');
    expect(pickupNetworkFor('UPS')?.switchLabel, 'Entrego en UPS Access Point');
    // Danny, 05-12-2026: the simulated workday's operators («GLS · prueba»).
    expect(pickupNetworkFor('GLS · prueba')?.button, 'ParcelShop');
    expect(pickupNetworkFor('Correos Express · prueba')?.id, 'correos_express');
    expect(pickupNetworkFor('DHL · prueba')?.id, 'dhl');
    expect(pickupNetworkFor('SEUR · prueba')?.id, 'seur');
    for (final none in ['Amazon', 'Amazon Road Transport', 'MRW', 'FedEx', 'Paack', '', null]) {
      expect(pickupNetworkFor(none), isNull, reason: '$none');
    }
    for (final n in pickupNetworksByCarrier.values) {
      expect('${n.name} ${n.button}'.toLowerCase(), isNot(contains('pick-up')));
    }
  });

  test('the switch is per network, off by default, and persists in setup', () async {
    final store = WorkspaceStore(memoryOnly: true)..setup = {'role': 'owner'};
    addTearDown(store.dispose);
    expect(store.enabledPickupNetwork('GLS'), isNull);
    await store.setPickupNetwork('gls', true);
    expect(store.setup['pickupNetworks'], ['gls']);
    expect(store.enabledPickupNetwork('GLS')?.button, 'ParcelShop');
    expect(store.enabledPickupNetwork('Correos'), isNull);
    await store.setPickupNetwork('gls', false);
    expect(store.enabledPickupNetwork('GLS'), isNull);
  });

  test('a pending delivery left at a point is effected, with the delivery tariff, and closes the day', () async {
    final store = WorkspaceStore(memoryOnly: true)
      ..setup = {'role': 'owner', 'workRouteId': 'R'}
      ..jobs = [
        {..._job(1, status: 'absent'), 'retryToday': true, 'recipientName': 'x'},
        _job(2),
      ];
    addTearDown(store.dispose);
    await store.recordWorkResult(1, deliveredAtPoint, allowRetryOutcome: true,
        billing: {'carrierId': 'gls-op', 'carrierName': 'GLS', 'pickupNetwork': 'gls',
          'tariffId': 't1', 'tariffVersionSnapshot': 1, 'unitPriceMinorSnapshot': 150,
          'currencySnapshot': 'EUR'});
    final job = store.jobs.first;
    expect(job['status'], deliveredAtPoint);
    expect(job['resolved'], isTrue);
    expect(job.containsKey('recipientName'), isFalse); // purged like any result
    expect(job['address'], isNull);
    await store.recordWorkResult(2, 'delivered');
    // A pickup can never be «delivered at a point».
    store.jobs.add(_job(3, kind: 'pickup'));
    expect(() => store.recordWorkResult(3, deliveredAtPoint), throwsStateError);
    store.jobs.removeLast();
    final summary = await store.closeWorkday();
    expect(summary['deliveredAtPoint'], 1);
    expect(summary['delivered'], 1);
    expect(summary['pending'], 0);
    // Danny, 05-12-2026: paid like a delivery, with the delivery tariff.
    expect(WorkdaySummary.unpriced(summary['jobs'][0] as Map), isFalse);
    expect(summary['incomeByCurrency'], {'EUR': 150});
    final csv = WorkdaySummary.csv(summary, employee: false);
    expect(csv, contains('"Entregas en punto de recogida (tarifa de entrega)";"1"'));
  });

  for (final dark in [false, true]) {
    testWidgets('pending card: «Reintentar» and three one-tap results, dark=$dark', (tester) async {
      var retried = 0, delivered = 0, point = 0, failed = 0;
      await tester.pumpWidget(MaterialApp(theme: riderBizTheme(brightness: dark ? Brightness.dark : Brightness.light),
        home: Scaffold(body: ListView(children: [
          ParcelIdentityCard(job: {..._job(7, status: 'absent'), 'carrierName': 'Correos'},
            network: pickupNetworkFor('Correos'),
            onRetry: () => retried++, onDelivered: () => delivered++,
            onNetwork: () => point++, onNotDelivered: () => failed++),
          PickupNetworkSwitch(network: pickupNetworkFor('GLS')!, value: false, onChanged: (_) {}),
        ]))));
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('No entregado · Reintento pendiente'), findsNothing);
      expect(find.text('Oficina o CityPaq'), findsOneWidget);
      expect(find.text('Entrego en GLS ParcelShop y Parcel Locker'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('retry-job-7')));
      await tester.tap(find.byKey(const ValueKey('pending-deliver-7')));
      await tester.tap(find.byKey(const ValueKey('pending-point-7')));
      await tester.tap(find.byKey(const ValueKey('pending-fail-7')));
      expect((retried, delivered, point, failed), (1, 1, 1, 1));
      // Touch targets of at least 48 dp.
      expect(tester.getSize(find.byKey(const ValueKey('retry-job-7'))).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(find.byKey(const ValueKey('pending-point-7'))).height, greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('without a network switched on, the card keeps two results', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: riderBizTheme(),
      home: Scaffold(body: ParcelIdentityCard(job: _job(8, status: 'absent'),
        onRetry: () {}, onDelivered: () {}, onNotDelivered: () {}))));
    expect(find.byKey(const ValueKey('pending-point-8')), findsNothing);
    expect(find.byKey(const ValueKey('pending-deliver-8')), findsOneWidget);
    expect(find.byKey(const ValueKey('pending-fail-8')), findsOneWidget);
  });
}
