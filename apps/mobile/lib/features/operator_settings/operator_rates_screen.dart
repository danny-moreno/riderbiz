import '../../theme/riderbiz_more_menu.dart';
import 'package:riderbiz_mobile/theme/riderbiz_gradient_surfaces.dart';
import '../workspace/workspace_components.dart';

import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import '../../data/local/riderbiz_database.dart';
import 'operator_tariff_service.dart';
import 'operator_area_screen.dart';
import 'pickup_network_switch.dart';
import '../operator_identification/pickup_networks.dart';
import '../workspace/workspace_store.dart';

/// Exact cents; never rounds an agreement entered with more than two decimals.
int? parseRateMinor(String text) {
  final value = text.trim();
  if (!RegExp(r'^\d{1,7}([.,]\d{1,2})?$').hasMatch(value)) return null;
  final parts = value.replaceAll(',', '.').split('.');
  return int.parse(parts.first) * 100 +
      (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
}

String formatRateMinor(int minor) =>
    '${minor ~/ 100},${(minor % 100).toString().padLeft(2, '0')}';

/// Reusable in onboarding step 6 and account administration.
class OperatorRatesScreen extends StatefulWidget {
  const OperatorRatesScreen({required this.database, this.store, super.key});
  final RiderBizDatabase database;
  /// Keeps «Entrego en `<red>`» (RB-PUNTO-001); without it the switch is hidden.
  final WorkspaceStore? store;
  @override
  State<OperatorRatesScreen> createState() => _OperatorRatesScreenState();
}

class _OperatorRatesScreenState extends State<OperatorRatesScreen> {
  late Future<List<LogisticsOperator>> _operators;
  String _search = '';
  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _operators = (widget.database.select(
      widget.database.logisticsOperators,
    )..where((row) => row.isActive.equals(true))).get();
  }

  Future<void> _edit([LogisticsOperator? operator]) async {
    final service = OperatorTariffService(widget.database);
    final rates = operator == null
        ? <OperatorTariff>[]
        : await service.activeTariffsForOperator(operatorId: operator.id);
    if (!mounted) return;
    final previous = rates.isEmpty ? null : rates.first;
    final values = await showDialog<({String name, int delivery, int pickup})>(
      context: context,
      builder: (_) => _RateDialog(operator: operator, previous: previous),
    );
    if (values == null || !mounted) return;
    try {
      final now = DateTime.now().toUtc();
      final id = now.microsecondsSinceEpoch.toString();
      if (operator == null) {
        final existing = await _operators;
        if (existing.any(
          (row) => row.name.trim().toLowerCase() == values.name.toLowerCase(),
        )) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Ese operador ya está configurado. Edita sus tarifas.',
              ),
            ),
          );
          return;
        }
        await service.createInitialConfiguration(
          operatorId: 'OP-$id',
          operatorName: values.name,
          tariffId: 'RATE-$id',
          unitPriceMinor: values.delivery,
          pickupUnitPriceMinor: values.pickup,
          currency: 'EUR',
          validFrom: now,
        );
      } else {
        await service.createTariffVersion(
          operatorId: operator.id,
          tariffId: 'RATE-$id',
          unitPriceMinor: values.delivery,
          pickupUnitPriceMinor: values.pickup,
          currency: previous?.currency ?? 'EUR',
          validFrom: now,
        );
      }
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tarifas guardadas. Los importes anteriores se conservan.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo guardar la tarifa. No se ha cambiado la configuración.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context), title: const Text('Operadores y tarifas')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _edit(),
      icon: const Icon(Icons.add),
      label: const Text('Agregar operador'),
    ),
    body: FutureBuilder<List<LogisticsOperator>>(
      future: _operators,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('No se pudieron cargar los operadores.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
          children: [
            const Text(
              'Cada entrega cuenta. Cada recogida también.',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text(
              'Configura el importe acordado por paquete con cada operador. '
              'Entrega y recogida tienen precios independientes. '
              'Los impuestos se contabilizan según la factura correspondiente.',
            ),
            const SizedBox(height: 20),
            TextField(
              decoration: const InputDecoration(
                labelText: 'Buscar operador',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) =>
                  setState(() => _search = value.trim().toLowerCase()),
            ),
            const SizedBox(height: 12),
            if (snapshot.data!.isEmpty)
              const Text(
                'Añade tus operadores habituales para configurar sus tarifas.',
              ),
            for (final operator in snapshot.data!.where(
              (row) => row.name.toLowerCase().contains(_search),
            ))
              FutureBuilder<List<OperatorTariff>>(
                future: OperatorTariffService(widget.database)
                    .activeTariffsForOperator(operatorId: operator.id),
                builder: (context, rate) {
                  final tariff = rate.data?.firstOrNull;
                  final network = widget.store == null ? null : pickupNetworkFor(operator.name);
                  final tile = ListTile(
                      title: Text(operator.name),
                      subtitle: Text(
                        tariff == null
                            ? 'Tarifa pendiente'
                            : 'Entrega: ${formatRateMinor(tariff.unitPriceMinor)} ${tariff.currency}\n'
                                  'Recogida: ${tariff.pickupUnitPriceMinor == null ? 'sin configurar' : '${formatRateMinor(tariff.pickupUnitPriceMinor!)} ${tariff.currency}'}',
                      ),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          key: ValueKey('operator-area-${operator.id}'),
                          tooltip: 'Zona de reparto',
                          icon: const Icon(Icons.map_outlined),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(
                              builder: (_) => OperatorAreaScreen(operatorName: operator.name))),
                        ),
                        const Icon(Icons.edit_outlined),
                      ]),
                      // Every operator can be opened, also «Tarifa pendiente».
                      onTap: () => _edit(operator),
                    );
                  return RiderBizGradientCard(
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    child: network == null ? tile : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      tile,
                      // One tap, without opening the rates (RB-PUNTO-001).
                      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: ListenableBuilder(listenable: widget.store!,
                          builder: (_, _) => PickupNetworkSwitch(network: network,
                            value: widget.store!.pickupNetworks.contains(network.id),
                            onChanged: (on) => widget.store!.setPickupNetwork(network.id, on)))),
                    ]),
                  );
                },
              ),
          ],
        );
      },
    ),
  );
}

class _RateDialog extends StatefulWidget {
  const _RateDialog({this.operator, this.previous});
  final LogisticsOperator? operator;
  final OperatorTariff? previous;
  @override
  State<_RateDialog> createState() => _RateDialogState();
}

class _RateDialogState extends State<_RateDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.operator?.name);
  late final _delivery = TextEditingController(
    text: widget.previous == null
        ? ''
        : formatRateMinor(widget.previous!.unitPriceMinor),
  );
  late final _pickup = TextEditingController(
    text: widget.previous?.pickupUnitPriceMinor == null
        ? ''
        : formatRateMinor(widget.previous!.pickupUnitPriceMinor!),
  );
  @override
  void dispose() {
    _name.dispose();
    _delivery.dispose();
    _pickup.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RiderBizGradientAlertDialog(
    title: Text(
      widget.operator == null ? 'Agregar operador' : 'Editar tarifas',
    ),
    content: SingleChildScrollView(
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: spaceWorkChildren([
            TextFormField(
              controller: _name,
              readOnly: widget.operator != null,
              decoration: const InputDecoration(labelText: 'Operador'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Indica el operador' : null,
            ),
            TextFormField(
              controller: _delivery,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Precio por entrega (€)',
              ),
              validator: (v) => (parseRateMinor(v ?? '') ?? 0) <= 0
                  ? 'Indica un importe mayor que cero, con hasta 2 decimales'
                  : null,
            ),
            TextFormField(
              controller: _pickup,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Precio por recogida (€)',
              ),
              validator: (v) => parseRateMinor(v ?? '') == null
                  ? 'Indica un importe desde 0, con hasta 2 decimales'
                  : null,
            ),
            const SizedBox(height: 12),
            const Text(
              'Los cambios se aplican a operaciones futuras. No recalculan importes ya registrados.',
            ),
          ]),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(context, (
            name: _name.text.trim(),
            delivery: parseRateMinor(_delivery.text)!,
            pickup: parseRateMinor(_pickup.text)!,
          ));
        },
        child: const Text('Guardar'),
      ),
    ],
  );
}
