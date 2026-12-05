import 'package:flutter/material.dart';

import '../../theme/riderbiz_truck_icon.dart';

import '../../data/local/riderbiz_database.dart';
import '../../theme/riderbiz_palette.dart';
import '../operator_settings/operator_tariff_service.dart';
import 'workspace_components.dart';
import 'workspace_finance.dart' show euro;
import 'vat_estimate.dart';
import 'workday_summary.dart' show deliveredAtPoint;

class RouteIncomeEstimate {
  const RouteIncomeEstimate(this.deliveries, this.pickups, this.unpriced);

  final int deliveries, pickups, unpriced;
  int get total => deliveries + pickups;

  static Future<RouteIncomeEstimate> load(
    RiderBizDatabase database,
    List<Map<String, dynamic>> jobs, {
    /// Income is estimated without IVA (Danny, 05-12-2026).
    int? vatRate = VatEstimate.generalRate,
  }) async {
    final ids = jobs
        .where((job) => job['status'] == 'pending')
        .map((job) => job['carrierId'])
        .whereType<String>()
        .toSet();
    final tariffs = <String, OperatorTariff>{};
    if (ids.isNotEmpty) {
      final operators = await (database.select(
        database.logisticsOperators,
      )..where((row) => row.isActive.equals(true))).get();
      final service = OperatorTariffService(database);
      final now = DateTime.now();
      await Future.wait([
        for (final operator in operators)
          if (ids.contains(operator.id))
            service
                .activeTariffsForOperator(operatorId: operator.id, at: now)
                .then((active) {
                  if (active.isNotEmpty) tariffs[operator.id] = active.first;
                }),
      ]);
    }
    var deliveries = 0, pickups = 0, unpriced = 0;
    for (final job in jobs) {
      final pickup = job['kind'] == 'pickup';
      final status = job['status'];
      int? minor;
      var included = false;
      if (status == 'pending') {
        final rate = tariffs[job['carrierId']];
        minor = rate != null && rate.currency == 'EUR'
            ? (pickup ? rate.pickupUnitPriceMinor : rate.unitPriceMinor)
            : null;
        included = rate?.pricesIncludeVat ?? false;
      } else if (pickup ? status == 'collected' : ['delivered', deliveredAtPoint].contains(status)) {
        final saved = job['unitPriceMinorSnapshot'];
        minor = job['currencySnapshot'] == 'EUR' && saved is int ? saved : null;
        included = job['vatIncludedSnapshot'] == true;
      } else {
        continue;
      }
      if (minor != null && minor >= 0) {
        minor = VatEstimate.base(minor, included: included, rate: vatRate);
      }
      if (minor == null || minor < 0) {
        unpriced++;
      } else if (pickup) {
        pickups += minor;
      } else {
        deliveries += minor;
      }
    }
    return RouteIncomeEstimate(deliveries, pickups, unpriced);
  }
}

class WorkdayPreparationOverview extends StatelessWidget {
  const WorkdayPreparationOverview({
    required this.pickup,
    required this.onKindChanged,
    required this.onScan,
    required this.onAddOperator,
    this.operatorSelector,
    required this.registered,
    this.countsReady = true,
    required this.lastZone,
    required this.estimate,
    required this.onVehicle,
    super.key,
  });

  final Widget? operatorSelector;
  final bool pickup, countsReady;
  final ValueChanged<bool> onKindChanged;
  final VoidCallback onScan, onVehicle, onAddOperator;
  final List<Map<String, dynamic>> registered;
  final String? lastZone;
  final Future<RouteIncomeEstimate?> estimate;

  @override
  Widget build(BuildContext context) {
    final pickups = registered.where((job) => job['kind'] == 'pickup').length;
    final colors = RiderBizColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WorkPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              workHeading('Lectura de paquetes'),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? colors.finance.withValues(alpha: .16)
                        : null,
                  ),
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? colors.finance
                        : null,
                  ),
                ),
                segments: const [
                  ButtonSegment(value: false, label: Text('Entregas')),
                  ButtonSegment(value: true, label: Text('Recogidas')),
                ],
                selected: {pickup},
                onSelectionChanged: (selected) =>
                    onKindChanged(selected.single),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onScan,
                icon: const Icon(Icons.document_scanner_outlined),
                label: Text(pickup ? 'Escanear recogida' : 'Escanear entrega'),
              ),
              if (lastZone != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.check_circle_outline, color: colors.delivered),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Última lectura · Zona $lastZone')),
                  ],
                ),
              ],
            ],
          ),
        ),
        ?operatorSelector,
        WorkPanel(
          child: Column(
            children: [
              IntrinsicHeight(
                child: Row(
                  children: [
                    _PreparationMetric(
                      'Entregas leídas',
                      countsReady ? '${registered.length - pickups}' : '—',
                    ),
                    const VerticalDivider(width: 16),
                    _PreparationMetric('Recogidas leídas', countsReady ? '$pickups' : '—'),
                  ],
                ),
              ),
              const Divider(height: 24),
              Row(
                children: [
                  const Expanded(child: Text('Paquetes registrados')),
                  Text(
                    countsReady ? '${registered.length}' : '—',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
            ],
          ),
        ),
        WorkPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              workHeading(
                'Ingresos estimados de la ruta',
                icon: Icons.euro_outlined,
              ),
              FutureBuilder<RouteIncomeEstimate?>(
                future: estimate,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Text('Consultando tarifas…');
                  }
                  final income = snapshot.data;
                  if (income == null) {
                    return const Text('No se pudieron consultar las tarifas.');
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        income.total == 0 && income.unpriced > 0
                            ? '—'
                            : euro(income.total),
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              color: colors.finance,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _PreparationMetric(
                            'Entregas',
                            euro(income.deliveries),
                          ),
                          _PreparationMetric('Recogidas', euro(income.pickups)),
                        ],
                      ),
                      workNote(
                        income.unpriced == 0
                            ? 'Sin IVA, según tarifas registradas'
                            : 'Previsión parcial. ${income.unpriced} servicios sin tarifa en EUR.',
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        OutlinedButton.icon(
          onPressed: onVehicle,
          icon: const RiderBizIcon(Icons.airport_shuttle_outlined),
          label: const Text('Zonas de carga'),
        ),
      ],
    );
  }
}

class _PreparationMetric extends StatelessWidget {
  const _PreparationMetric(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        Text(label, textAlign: TextAlign.center),
      ],
    ),
  );
}
