import 'package:flutter/material.dart';

import '../../data/local/riderbiz_database.dart';
import '../operator_settings/operator_rates_screen.dart';
import '../operator_settings/operator_tariff_service.dart';
import 'workday_report_view.dart';
import 'workday_summary.dart' show LaterTariff;
import 'workspace_store.dart';

/// After the rider completes a tariff from the day report, services of closed
/// days with no amount take it (never a service already priced).
Future<int> applyLaterTariffs(WorkspaceStore store, RiderBizDatabase database) async {
  final operators = await (database.select(database.logisticsOperators)
        ..where((row) => row.isActive.equals(true))).get();
  final tariffs = <String, LaterTariff>{};
  for (final operator in operators) {
    final tariff = (await OperatorTariffService(database)
        .activeTariffsForOperator(operatorId: operator.id)).firstOrNull;
    if (tariff == null) continue;
    tariffs[operator.id] = (id: tariff.id, version: tariff.version, delivery: tariff.unitPriceMinor,
        pickup: tariff.pickupUnitPriceMinor, currency: tariff.currency,
        vatIncluded: tariff.pricesIncludeVat);
  }
  return tariffs.isEmpty ? 0 : store.applyLaterTariffs(tariffs);
}

/// «N servicios sin tarifa» in the day report: opens the rates, then prices
/// those services and shows the report again with the new amounts.
Future<void> fixUnpricedFromReport(BuildContext context, WorkspaceStore store,
    RiderBizDatabase database, String closureId, {required bool replaceReport}) async {
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  await navigator.push<void>(MaterialPageRoute<void>(builder: (_) => OperatorRatesScreen(database: database, store: store)));
  int priced;
  try {
    priced = await applyLaterTariffs(store, database);
  } catch (_) {
    messenger?.showSnackBar(const SnackBar(content: Text('No se pudo aplicar la tarifa. Vuelve a intentarlo.')));
    return;
  }
  if (priced == 0) return;
  messenger?.showSnackBar(SnackBar(content: Text(priced == 1
      ? '1 servicio valorado con la nueva tarifa (estimación hasta conciliar).'
      : '$priced servicios valorados con la nueva tarifa (estimación hasta conciliar).')));
  final updated = store.workdayClosures.where((c) => c['id'] == closureId).firstOrNull;
  if (!replaceReport || updated == null || !navigator.mounted) return;
  await navigator.pushReplacement<void, void>(MaterialPageRoute<void>(builder: (context) => WorkdaySummaryScreen(
    summary: updated, employee: store.setup['role'] == 'employee', history: store.workdayClosures,
    onFixUnpriced: (reportContext) => fixUnpricedFromReport(reportContext, store, database, closureId,
        replaceReport: true))));
}
