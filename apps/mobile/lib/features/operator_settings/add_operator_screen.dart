import '../../theme/riderbiz_more_menu.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import '../operator_identification/carrier_directory.dart';

import '../../theme/riderbiz_header.dart';

import '../../theme/riderbiz_action_spacing.dart';

import '../../data/local/riderbiz_database.dart';
import '../../theme/riderbiz_palette.dart';
import '../workspace/workspace_components.dart';
import 'add_operator_service.dart';
import 'pickup_network_switch.dart';
import 'vat_price_choice.dart';
import '../operator_identification/pickup_networks.dart';
import '../workspace/workspace_store.dart';
import 'operator_area_screen.dart';
import 'operator_rates_screen.dart' show parseRateMinor;

class AddOperatorScreen extends StatefulWidget {
  const AddOperatorScreen({required this.database, this.initialName = '', this.askArea = true,
    this.store, super.key});
  final RiderBizDatabase database;
  /// Keeps «Entrego en `<red>`» (RB-PUNTO-001); without it the switch is hidden.
  final WorkspaceStore? store;
  /// Opens «Zona de reparto» after saving (off in widget tests).
  final bool askArea;
  /// Carrier read on a label; the rider can still edit it.
  final String initialName;

  @override
  State<AddOperatorScreen> createState() => _AddOperatorScreenState();
}

class _AddOperatorScreenState extends State<AddOperatorScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initialName);
  final _days = TextEditingController(text: '7');
  final _delivery = TextEditingController();
  final _pickup = TextEditingController();
  OperatorDuration _duration = OperatorDuration.today;
  bool _saving = false;
  bool _pricesIncludeVat = false;
  bool? _pickupPoints; // null: as saved for that network
  String? _error, _submittedValues;
  AddOperatorRequest? _submitted;

  @override
  void dispose() {
    _name.dispose();
    _days.dispose();
    _delivery.dispose();
    _pickup.dispose();
    super.dispose();
  }

  int? get _dayCount => int.tryParse(_days.text.trim());

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final values = '${_name.text.trim()}|${_delivery.text}|${_pickup.text}|'
        '${_duration.name}|${_duration == OperatorDuration.days ? _dayCount : 1}|$_pricesIncludeVat';
    if (_submittedValues != values) {
      final now = DateTime.now();
      _submitted = AddOperatorRequest(
        id: 'PREP-${now.microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}',
        name: _name.text,
        deliveryMinor: parseRateMinor(_delivery.text)!,
        pickupMinor: parseRateMinor(_pickup.text)!,
        at: now,
        duration: _duration,
        days: _duration == OperatorDuration.days ? _dayCount! : 1,
        pricesIncludeVat: _pricesIncludeVat,
      );
      _submittedValues = values;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await AddOperatorService(widget.database).save(_submitted!);
      final network = pickupNetworkFor(_submitted!.name);
      final pickupPoints = _pickupPoints;
      if (network != null && widget.store != null && pickupPoints != null &&
          pickupPoints != widget.store!.pickupNetworks.contains(network.id)) {
        await widget.store!.setPickupNetwork(network.id, pickupPoints);
      }
      if (!mounted) return;
      setState(() => _saving = false);
      // New step (Danny, 27/11/2026): the operator's delivery area, filled
      // with the usual area; confirming keeps it.
      if (widget.askArea) {
        await Navigator.push<bool>(context, MaterialPageRoute(
            builder: (_) => OperatorAreaScreen(operatorName: _submitted!.name)));
        if (!mounted) return;
      }
      Navigator.pop(context, true);
    } on OperatorAlreadyConfigured {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Ese operador ya está configurado. Revisa sus tarifas en '
            'Configuración → Operadores y tarifas.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'No se pudo guardar el operador. Conservamos lo que has escrito '
            'para que puedas reintentar.';
      });
    }
  }

  Widget _durationChoice(String label, OperatorDuration value) {
    final palette = RiderBizPalette.of(context);
    final selected = _duration == value;
    return ChoiceChip(
      key: ValueKey('operator-duration-${value.name}'),
      label: SizedBox(width: double.infinity, child: Text(label, textAlign: TextAlign.center)),
      selected: selected,
      showCheckmark: false,
      selectedColor: rbVolt,
      labelStyle: TextStyle(
        color: selected ? rbMidnight : palette.foreground,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      onSelected: _saving ? null : (_) => setState(() => _duration = value),
    );
  }

  Widget _periodNote() {
    if (_duration == OperatorDuration.permanent) return const SizedBox.shrink();
    if (_duration == OperatorDuration.today) {
      return workNote('Disponible hasta el final de hoy.');
    }
    final days = _dayCount;
    if (days == null || days < 1 || days > 3650) {
      return workNote('Desde hoy, incluido.');
    }
    final now = DateTime.now();
    final last = DateTime(now.year, now.month, now.day + days - 1);
    String date(DateTime value) => '${value.day.toString().padLeft(2, '0')}/'
        '${value.month.toString().padLeft(2, '0')}/${value.year}';
    final start = date(now);
    final end = date(last);
    return workNote('Desde hoy, incluido · Del $start al $end');
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context), title: const Text('Añadir operador')),
      body: Form(
        key: _form,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 20, 20, RiderBizActionSpacing.bottom(context, fallback: 20)),
          children: [
            WorkPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    key: const Key('new-operator-name'),
                    controller: _name,
                    enabled: !_saving,
                    maxLength: 120,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Nombre del operador',
                      errorMaxLines: 3,
                      counterText: '',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Indica el nombre del operador'
                        : null,
                    onChanged: (_) => setState(() {}),
                  ),
                  // Carriers of the single operators list, name only and no
                  // logos (Danny, 05-12-2026). One tap completes the exact
                  // name, as printed on its labels, and sets «Definitivo».
                  if (!_saving && carrierSuggestions(_name.text).isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _CarrierList(
                      names: carrierSuggestions(_name.text),
                      onPick: (name) => setState(() {
                        _name.value = TextEditingValue(text: name,
                            selection: TextSelection.collapsed(offset: name.length));
                        _duration = OperatorDuration.permanent;
                      }),
                    ),
                    workNote('¿No está en la lista? Escríbelo entero y guárdalo igual.'),
                  ],
                  const SizedBox(height: 20),
                  workHeading('¿Durante cuánto tiempo?'),
                  // Equal thirds, like «Sin IVA · Con IVA» (Danny, 05-12-2026).
                  EqualChoiceRow(children: [
                    _durationChoice('Solo hoy', OperatorDuration.today),
                    _durationChoice('Por días', OperatorDuration.days),
                    _durationChoice('Definitivo', OperatorDuration.permanent),
                  ]),
                  if (_duration == OperatorDuration.days) ...[
                    const SizedBox(height: 18),
                    TextFormField(
                      key: const Key('new-operator-days'),
                      controller: _days,
                      enabled: !_saving,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Número de días', errorMaxLines: 3,
                      ),
                      onChanged: (_) => setState(() {}),
                      validator: (_) => _dayCount == null || _dayCount! < 1 ||
                              _dayCount! > 3650
                          ? 'Indica entre 1 y 3650 días'
                          : null,
                    ),
                  ],
                  _periodNote(),
                  const SizedBox(height: 20),
                  workHeading('Tarifas acordadas'),
                  VatPriceChoice(
                    includesVat: _pricesIncludeVat,
                    onChanged: _saving ? null : (value) => setState(() => _pricesIncludeVat = value),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    key: const Key('new-operator-delivery'),
                    controller: _delivery,
                    enabled: !_saving,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Precio por entrega (€)', errorMaxLines: 3,
                    ),
                    validator: (value) => (parseRateMinor(value ?? '') ?? 0) <= 0
                        ? 'Indica un importe mayor que cero, con hasta 2 decimales'
                        : null,
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    key: const Key('new-operator-pickup'),
                    controller: _pickup,
                    enabled: !_saving,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Precio por recogida (€)', errorMaxLines: 3,
                    ),
                    validator: (value) => parseRateMinor(value ?? '') == null
                        ? 'Indica un importe desde 0, con hasta 2 decimales'
                        : null,
                  ),
                  if (widget.store != null)
                    if (pickupNetworkFor(_name.text) case final network?)
                      PickupNetworkSwitch(network: network,
                        value: _pickupPoints ?? widget.store!.pickupNetworks.contains(network.id),
                        onChanged: _saving ? null : (on) => setState(() => _pickupPoints = on)),
                  workNote('Los servicios anteriores conservan su tarifa.'),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Semantics(
                      liveRegion: true,
                      child: Text(_error!, style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      )),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    key: const Key('new-operator-save'),
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Guardando…' : 'Guardar operador'),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The matching carriers under the name field, one row each.
class _CarrierList extends StatelessWidget {
  const _CarrierList({required this.names, required this.onPick});
  final List<String> names;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = RiderBizColors.of(context);
    return Material(
      key: const Key('operator-suggestions'),
      color: colors.finance.withValues(alpha: .08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < names.length; i++) ...[
          if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
          ListTile(
            key: Key('operator-suggestion-${names[i]}'),
            dense: true,
            title: Text(names[i], style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            onTap: () => onPick(names[i]),
          ),
        ],
      ]),
    );
  }
}
