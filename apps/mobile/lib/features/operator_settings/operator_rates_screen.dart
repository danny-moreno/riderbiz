import '../../theme/riderbiz_more_menu.dart';
import 'package:riderbiz_mobile/theme/riderbiz_gradient_surfaces.dart';
import '../workspace/workspace_components.dart';

import 'package:drift/drift.dart' show BooleanExpressionOperators, OrderingTerm;
import 'package:flutter/material.dart';

import 'add_operator_screen.dart';

import '../../theme/riderbiz_header.dart';
import '../../theme/riderbiz_action_spacing.dart';
import '../../theme/riderbiz_palette.dart';

import '../../data/local/riderbiz_database.dart';
import 'operator_tariff_service.dart';
import 'operator_area_screen.dart';
import 'vat_price_choice.dart';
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

/// An operator with its latest tariff, valid or not (Danny, 05-12-2026:
/// usual operators on top, one-off collaborations below as history).
typedef _OperatorRow = ({LogisticsOperator operator, OperatorTariff? latest, OperatorTariff? active});

class _OperatorRatesScreenState extends State<OperatorRatesScreen> {
  late Future<List<_OperatorRow>> _operators;
  String _search = '';
  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _operators = _load();
  }

  Future<List<_OperatorRow>> _load() async {
    final db = widget.database;
    final operators = await (db.select(db.logisticsOperators)
      ..where((row) => row.isActive.equals(true))).get();
    final service = OperatorTariffService(db);
    return [
      for (final operator in operators) (
        operator: operator,
        latest: await (db.select(db.operatorTariffs)
              ..where((row) => row.operatorId.equals(operator.id) & row.isActive.equals(true))
              ..orderBy([(row) => OrderingTerm.desc(row.version)])
              ..limit(1)).getSingleOrNull(),
        active: (await service.activeTariffsForOperator(operatorId: operator.id)).firstOrNull,
      ),
    ];
  }

  /// Soft delete: the operator leaves the list and new workdays; past
  /// workdays and accounts keep their amounts (records are kept by law).
  Future<void> _delete(LogisticsOperator operator) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => RiderBizGradientAlertDialog(
      title: Text('¿Eliminar ${operator.name}?'),
      content: const Text('Deja de aparecer en tu lista y en las jornadas nuevas. '
          'Tus cuentas y jornadas anteriores conservan sus importes.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(key: const Key('operator-delete-confirm'),
          style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError),
          onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar')),
      ],
    ));
    if (confirmed != true || !mounted) return;
    try {
      await OperatorTariffService(widget.database).retireOperator(operator.id, at: DateTime.now().toUtc());
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${operator.name} eliminado. Tus cuentas no cambian.')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo eliminar. No se ha cambiado nada.')));
    }
  }

  Future<void> _edit([LogisticsOperator? operator]) async {
    final service = OperatorTariffService(widget.database);
    final rates = operator == null
        ? <OperatorTariff>[]
        : await service.activeTariffsForOperator(operatorId: operator.id);
    if (!mounted) return;
    final previous = rates.isEmpty ? null : rates.first;
    final values = await showDialog<({String name, int delivery, int pickup, bool vat})>(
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
          (row) => row.operator.name.trim().toLowerCase() == values.name.toLowerCase(),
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
          pricesIncludeVat: values.vat,
          currency: 'EUR',
          validFrom: now,
        );
      } else {
        await service.createTariffVersion(
          operatorId: operator.id,
          tariffId: 'RATE-$id',
          unitPriceMinor: values.delivery,
          pickupUnitPriceMinor: values.pickup,
          pricesIncludeVat: values.vat,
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

  /// «Habituales»: tariff without end date. «Colaboraciones puntuales»:
  /// «Solo hoy» or «Por días», current first, then the ended ones.
  List<(String, String, List<_OperatorRow>)> _sections(List<_OperatorRow> all) {
    final shown = all.where((row) => row.operator.name.toLowerCase().contains(_search)).toList();
    final usual = shown.where((row) => row.latest == null || row.latest!.validUntil == null).toList()
      ..sort((a, b) => a.operator.name.toLowerCase().compareTo(b.operator.name.toLowerCase()));
    final oneOff = shown.where((row) => row.latest?.validUntil != null).toList()
      ..sort((a, b) => b.latest!.validUntil!.compareTo(a.latest!.validUntil!));
    return [
      if (usual.isNotEmpty) ('Habituales', 'Definitivos. Se usan en cada jornada.', usual),
      if (oneOff.isNotEmpty) ('Colaboraciones puntuales', 'Historial de «Solo hoy» y «Por días».', oneOff),
    ];
  }

  Widget _operatorCard(BuildContext context, _OperatorRow row) {
    final operator = row.operator;
    final tariff = row.active ?? row.latest;
    final theme = Theme.of(context);
    final colors = RiderBizColors.of(context);
    final network = widget.store == null ? null : pickupNetworkFor(operator.name);
    final until = row.latest?.validUntil;
    final ended = until != null && row.active == null;
    Widget action(String key, String tooltip, IconData icon, VoidCallback onPressed, {Color? color}) => IconButton(
      key: ValueKey('operator-$key-${operator.id}'), tooltip: tooltip, onPressed: onPressed,
      iconSize: 19, style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      constraints: const BoxConstraints.tightFor(width: 36, height: 36), padding: EdgeInsets.zero,
      icon: Icon(icon, color: color));
    final tile = Padding(padding: const EdgeInsets.fromLTRB(16, 10, 10, 10), child: Row(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(operator.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(tariff == null ? 'Tarifa pendiente'
              : 'Entrega ${formatRateMinor(tariff.unitPriceMinor)} € · Recogida '
                '${tariff.pickupUnitPriceMinor == null ? 'sin configurar' : '${formatRateMinor(tariff.pickupUnitPriceMinor!)} €'} · '
                '${tariff.pricesIncludeVat ? 'Con IVA' : 'Sin IVA'}',
            style: theme.textTheme.bodySmall),
          if (until != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(
            ended ? 'Terminado el ${_day(until.subtract(const Duration(seconds: 1)))}'
                : 'Activo hasta el ${_day(until.subtract(const Duration(seconds: 1)))}',
            key: ValueKey('operator-period-${operator.id}'),
            style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600,
              color: ended ? colors.pending : colors.delivered))),
        ])),
        // Three compact actions grouped in one small bar (Danny, 05-12-2026).
        Container(
          decoration: BoxDecoration(border: Border.all(color: RiderBizPalette.of(context).border),
            borderRadius: BorderRadius.circular(10)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            action('area', 'Zona de reparto', Icons.map_outlined, () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => OperatorAreaScreen(operatorName: operator.name)))),
            action('edit', 'Editar tarifas', Icons.edit_outlined, () => _edit(operator)),
            action('delete', 'Eliminar operador', Icons.delete_outline, () => _delete(operator),
              color: theme.colorScheme.error),
          ])),
      ]));
    return RiderBizGradientCard(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(borderRadius: BorderRadius.circular(12), onTap: () => _edit(operator),
        child: network == null ? tile : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          tile,
          // One tap, without opening the rates (RB-PUNTO-001).
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: ListenableBuilder(listenable: widget.store!,
              builder: (_, _) => PickupNetworkSwitch(network: network,
                value: widget.store!.pickupNetworks.contains(network.id),
                onChanged: (on) => widget.store!.setPickupNetwork(network.id, on)))),
        ])),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context), title: const Text('Operadores y tarifas')),
    // Fixed bar under the list, as «Añadir repartidor» in Equipo: it never
    // covers an operator card (Danny, 05-12-2026).
    bottomNavigationBar: SafeArea(top: false, bottom: RiderBizActionSpacing.safeAreaBottom(context), child: Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, RiderBizActionSpacing.bottom(context)),
      child: FilledButton.icon(
        key: const Key('rates-add-operator'),
        // The approved operator setup, with the list of carriers.
        onPressed: () async {
          final saved = await Navigator.push<bool>(context, MaterialPageRoute(
              builder: (_) => AddOperatorScreen(database: widget.database, store: widget.store)));
          if (saved == true && mounted) setState(_reload);
        },
        icon: const Icon(Icons.add),
        style: FilledButton.styleFrom(textStyle: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 14)),
        label: const Text('Agregar operador')))),
    body: FutureBuilder<List<_OperatorRow>>(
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
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          children: [
            const Text(
              'Cada entrega cuenta. Cada recogida también.',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text(
              'Configura el importe acordado por paquete con cada operador. '
              'Entrega y recogida tienen precios independientes. '
              'Indica si tus precios son con o sin IVA.',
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
            for (final (title, detail, rows) in _sections(snapshot.data!)) ...[
              const SizedBox(height: 14),
              Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(detail, style: Theme.of(context).textTheme.bodySmall),
              for (final row in rows) _operatorCard(context, row),
            ],
          ],
        );
      },
    ),
  );
}

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
String _day(DateTime date) {
  final local = date.toLocal();
  return '${local.day} ${_months[local.month - 1]}';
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
  late bool _vat = widget.previous?.pricesIncludeVat ?? false;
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
            VatPriceChoice(includesVat: _vat, onChanged: (v) => setState(() => _vat = v)),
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
            vat: _vat,
          ));
        },
        child: const Text('Guardar'),
      ),
    ],
  );
}
