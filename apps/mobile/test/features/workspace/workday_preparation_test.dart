import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/operator_settings/operator_tariff_service.dart';
import 'package:riderbiz_mobile/features/workspace/workday_preparation.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

Map<String, dynamic> _job(String id, {bool pickup = false}) => {
  'id': id,
  'kind': pickup ? 'pickup' : 'delivery',
  'status': 'pending',
  'carrierId': 'C1',
};

void main() {
  test(
    'pickup capture classifies new jobs, preserves existing jobs and ends',
    () async {
      final store = WorkspaceStore(memoryOnly: true)..jobs = [_job('old')];
      addTearDown(store.dispose);
      final token = store.beginPickupCapture();
      final save = store.saveJobs([_job('old'), _job('new')]);
      store.endPickupCapture(token);
      await save;
      expect(store.jobs.map((job) => job['kind']), ['delivery', 'pickup']);
      await store.saveJobs([...store.jobs, _job('later')]);
      expect(store.jobs.map((job) => job['kind']), [
        'delivery',
        'pickup',
        'delivery',
      ]);
    },
  );

  test('estimate uses different tariffs and flags unknown prices', () async {
    final database = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await OperatorTariffService(database).createInitialConfiguration(
      operatorId: 'C1',
      operatorName: 'Operador de prueba',
      tariffId: 'T1',
      unitPriceMinor: 150,
      pickupUnitPriceMinor: 250,
      currency: 'EUR',
      validFrom: DateTime.utc(2020),
    );
    final estimate = await RouteIncomeEstimate.load(database, [
      _job('delivery'),
      _job('pickup', pickup: true),
      {..._job('unknown'), 'carrierId': 'UNKNOWN'},
      {..._job('cancelled'), 'status': 'cancelled'},
      {
        ..._job('collected', pickup: true),
        'status': 'collected',
        'currencySnapshot': 'EUR',
        'unitPriceMinorSnapshot': 125,
      },
    ]);
    expect(estimate.deliveries, 150);
    expect(estimate.pickups, 375);
    expect(estimate.total, 525);
    expect(estimate.unpriced, 1);
  });
}
