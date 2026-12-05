import '../operator_identification/pickup_networks.dart';
import '../operator_settings/pickup_network_switch.dart';
import 'package:riderbiz_mobile/theme/riderbiz_gradient_surfaces.dart';
import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import '../../theme/riderbiz_truck_icon.dart';

import '../../theme/riderbiz_logo.dart';

import '../../data/local/riderbiz_database.dart';
import '../operator_settings/operator_rates_screen.dart';
import '../operator_settings/operator_tariff_service.dart';
import '../team/team_screen.dart';
import '../workspace/workspace_components.dart';
import '../workspace/workspace_store.dart';
import '../workspace/vehicle_editor.dart';
import 'territory_selector.dart';

class RiderBizOnboarding extends StatefulWidget {
  const RiderBizOnboarding({
    required this.store,
    required this.database,
    required this.onCompleted,
    required this.localReview,
    super.key,
  });
  final WorkspaceStore store;
  final RiderBizDatabase database;
  final VoidCallback onCompleted;
  final bool localReview;
  @override
  State<RiderBizOnboarding> createState() => _RiderBizOnboardingState();
}

class _RiderBizOnboardingState extends State<RiderBizOnboarding> {
  late final Map<String, dynamic> _draft = Map.from(widget.store.setup);
  late int _step = (_draft['step'] as int? ?? 0).clamp(0, 10);
  late final _email = TextEditingController(
    text: _draft['email'] as String? ?? '',
  );
  late final _name = TextEditingController(text: widget.store.name);
  late List<Map<String, dynamic>> _areas = (_draft['areas'] as List? ?? [])
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();
  late final Map<String, Map<String, String>> _rates = {
    for (final entry in (_draft['rates'] as Map? ?? {}).entries)
      entry.key as String: Map<String, String>.from(entry.value as Map),
  };
  late bool _terms = _draft['termsReviewed'] == true,
      _privacy = _draft['privacyReviewed'] == true,
      _subscriptionReview = _draft['planReviewed'] == true;
  bool _busy = false;
  late String? _role = _draft['role'] as String?;
  late final Set<String> _pickupNetworks = {
    for (final id in (_draft['pickupNetworks'] as List? ?? const [])) if (id is String) id,
  };
  String _search = '';
  String? _error;
  late final _billingName = TextEditingController(
        text: (_draft['billing'] as Map?)?['name'] as String? ?? '',
      ),
      _taxId = TextEditingController(
        text: (_draft['billing'] as Map?)?['taxId'] as String? ?? '',
      ),
      _billingAddress = TextEditingController(
        text: (_draft['billing'] as Map?)?['address'] as String? ?? '',
      );
  static const _operators = [
    'Amazon',
    'CTT Express',
    'Correos',
    'Correos Express',
    'DHL',
    'DPD',
    'FedEx',
    'GLS',
    'InPost',
    'MRW',
    'SEUR',
    'UPS',
  ];
  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    _billingName.dispose();
    _taxId.dispose();
    _billingAddress.dispose();
    super.dispose();
  }

  Future<void> _persist() async {
    _draft.addAll({
      'step': _step,
      'email': _email.text.trim(),
      'role': _role,
      'areas': _areas,
      'rates': _rates,
      'termsReviewed': _terms,
      'privacyReviewed': _privacy,
      'planReviewed': _subscriptionReview,
      'billing': {
        'name': _billingName.text,
        'taxId': _taxId.text,
        'address': _billingAddress.text,
      },
    });
    await widget.store.saveSetup(_draft);
  }

  Future<void> _next() async {
    setState(() => _error = null);
    if (_step == 1 &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(_email.text.trim())) {
      setState(() => _error = 'Introduce un correo válido.');
      return;
    }
    if (_step == 2 && !widget.localReview) {
      setState(
        () => _error = 'La verificación requiere conectar el servicio de identidad. No se ha verificado esta cuenta.',
      );
      return;
    }
    if (_step == 3 && (!_terms || !_privacy)) {
      setState(
        () => _error =
            'Revisa y acepta las condiciones y el aviso de privacidad.',
      );
      return;
    }
    if (_step == 4 && _name.text.trim().isEmpty) {
      setState(() => _error = 'Introduce tu nombre o alias.');
      return;
    }
    if (_step == 5 && _role == null) {
      setState(() => _error = 'Elige cómo trabajas.');
      return;
    }
    if (_step == 5 && _role == 'employee' && !widget.localReview) {
      setState(
        () => _error = 'El enlace debe confirmarse mediante el servicio de cuentas antes de continuar.',
      );
      return;
    }
    if (_step == 6 &&
        (_rates.isEmpty ||
            (_role != 'employee' &&
                _rates.values.any(
                  (v) =>
                      (parseRateMinor(v['delivery'] ?? '') ?? 0) <= 0 ||
                      parseRateMinor(v['pickup'] ?? '') == null,
                )))) {
      setState(
        () => _error =
            'Selecciona al menos un operador y completa sus dos tarifas.',
      );
      return;
    }
    if (_step == 7 && _areas.isEmpty) {
      setState(() => _error = 'Selecciona al menos una localidad y sus CP.');
      return;
    }
    if (_step == 8 && widget.store.zones.isEmpty) {
      setState(
        () => _error = 'Revisa y guarda la distribución en la furgoneta.',
      );
      return;
    }
    if (_step == 9 && !_subscriptionReview) {
      setState(
        () => _error =
            'Confirma que has revisado las condiciones del plan de prueba.',
      );
      return;
    }
    if (_step == 9 &&
        _role == 'owner' &&
        (_billingName.text.trim().isEmpty ||
            _taxId.text.trim().isEmpty ||
            _billingAddress.text.trim().isEmpty)) {
      setState(() => _error = 'Completa los datos de facturación de prueba.');
      return;
    }
    setState(() => _busy = true);
    try {
      if (_step == 4) {
        await widget.store.saveProfile(_name.text, widget.store.photoPath);
      }
      if (_step == 10) {
        if (!widget.localReview) {
          throw StateError('Real identity and subscription required');
        }
        await widget.database.transaction(() async {
          final existing = await widget.database
              .select(widget.database.logisticsOperators)
              .get();
          for (final entry
              in (_role == 'employee'
                      ? <String, Map<String, String>>{}
                      : _rates)
                  .entries) {
            final old = existing
                .where((o) => o.name.toLowerCase() == entry.key.toLowerCase())
                .firstOrNull;
            final now = DateTime.now().toUtc();
            final tariffs = OperatorTariffService(widget.database);
            final delivery = parseRateMinor(entry.value['delivery']!)!,
                pickup = parseRateMinor(entry.value['pickup']!)!;
            if (old == null) {
              await tariffs.createInitialConfiguration(
                operatorId: 'OP-ONB-${entry.key.replaceAll(' ', '-')}',
                operatorName: entry.key,
                tariffId: 'RATE-${entry.key}-${now.microsecondsSinceEpoch}',
                unitPriceMinor: delivery,
                pickupUnitPriceMinor: pickup,
                currency: 'EUR',
                validFrom: now,
              );
            } else {
              final active = await tariffs.activeTariffsForOperator(
                operatorId: old.id,
              );
              if (active.isNotEmpty &&
                  (active.first.unitPriceMinor != delivery ||
                      active.first.pickupUnitPriceMinor != pickup)) {
                await tariffs.createTariffVersion(
                  operatorId: old.id,
                  tariffId: 'RATE-${old.id}-${now.microsecondsSinceEpoch}',
                  unitPriceMinor: delivery,
                  pickupUnitPriceMinor: pickup,
                  currency: 'EUR',
                  validFrom: now,
                );
              }
            }
          }
        });
        _draft.addAll({
          'completed': true,
          'reviewOnly': true,
          'identityVerified': false,
          'subscriptionActive': false,
          'billing': {
            'name': _billingName.text.trim(),
            'taxId': _taxId.text.trim(),
            'address': _billingAddress.text.trim(),
          },
        });
        await _persist();
        if (mounted) widget.onCompleted();
        return;
      }
      setState(() => _step++);
      await _persist();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo guardar el avance. Tus datos anteriores se conservan.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextField(
      controller: c,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: label),
    ),
  );
  Future<void> _vehicle() async {
    final zones = widget.store.zones.isEmpty
        ? proposedZones(_areas)
        : widget.store.zones;
    await Navigator.push(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => VehicleEditor(store: widget.store, initialZones: zones),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      'Más control en cada entrega.',
      'Tu correo electrónico',
      'Verifica tu cuenta',
      'Empecemos con confianza',
      'Tu perfil',
      '¿Cómo trabajas?',
      'Tus operadores habituales',
      'Tu zona de trabajo',
      '¿Cómo tienes configurada la carga en tu furgoneta?',
      'Elige tu plan',
      'Todo listo para empezar',
    ];
    return Scaffold(
      appBar: AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context),
        title: RiderBizHeaderLogo(backgroundColor: Theme.of(context).colorScheme.surface,
        ),
        leading: _step == 0
            ? null
            : IconButton(
                tooltip: 'Paso anterior',
                onPressed: _busy
                    ? null
                    : () {
                        setState(() => _step--);
                        _persist();
                      },
                icon: const Icon(Icons.arrow_back),
              ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            key: ValueKey('setup-step-$_step'),
            padding: const EdgeInsets.all(24),
            children: spaceWorkChildren([
              if (widget.localReview)
                const Text(
                  'REVISIÓN LOCAL · sin alta, verificación ni cobros reales',
                  style: TextStyle(fontSize: 11),
                ),
              if (_step > 0) ...[
                Text('Paso $_step de 10'),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: _step / 10),
                const SizedBox(height: 24),
              ],
              Text(
                titles[_step],
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 20),
              if (_step == 0) ...[
                const Text(
                  'El ecosistema de RiderBiz',
                  style: TextStyle(fontSize: 18),
                ),
                const SizedBox(height: 20),
                const ListTile(
                  leading: Icon(Icons.document_scanner_outlined),
                  title: Text(
                    'Escanea tus paquetes, optimiza tus zonas y recorridos.',
                  ),
                ),
                const ListTile(
                  leading: Icon(Icons.eco_outlined),
                  title: Text('Te acompañamos para hacer crecer tu actividad.'),
                ),
                const ListTile(
                  leading: Icon(Icons.receipt_long_outlined),
                  title: Text(
                    'Tu contabilidad e informes fiscales, en un solo lugar.',
                  ),
                ),
                const Text(
                  'muévete. entrega. crece.',
                  textAlign: TextAlign.center,
                ),
              ],
              if (_step == 1) ...[
                const Text('Un correo para acceder y recuperar tu cuenta.'),
                const SizedBox(height: 20),
                _field(
                  _email,
                  'Correo electrónico',
                  keyboard: TextInputType.emailAddress,
                ),
              ],
              if (_step == 2) ...[
                Text('Cuenta: ${_email.text}'),
                const SizedBox(height: 20),
                const Text(
                  'La verificación de correo requiere el servicio de identidad. No se genera ni se valida un código ficticio.',
                ),
                if (widget.localReview)
                  workNote(
                    'Puedes continuar para revisar las pantallas. La cuenta quedará sin verificar.',
                  ),
              ],
              if (_step == 3) ...[
                const Text(
                  'Antes de empezar, revisa las condiciones de uso y el tratamiento de tus datos.',
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('He revisado las condiciones de uso'),
                  value: _terms,
                  onChanged: (v) => setState(() => _terms = v ?? false),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('He revisado el aviso de privacidad'),
                  value: _privacy,
                  onChanged: (v) => setState(() => _privacy = v ?? false),
                ),
                workNote(
                  'En revisión local estas casillas registran la revisión del flujo, no un consentimiento contractual de producción. Los documentos legales deben conectarse antes del alta real.',
                ),
              ],
              if (_step == 4) ...[
                _field(_name, 'Nombre o alias'),
                const Text(
                  'Idioma: Español\nZona horaria: según el dispositivo',
                ),
                workNote(
                  'La foto de perfil es opcional y se puede añadir desde Más.',
                ),
              ],
              if (_step == 5) ...[
                RadioGroup<String>(
                  groupValue: _role,
                  onChanged: (v) => setState(() => _role = v),
                  child: const Column(
                    children: [
                      RadioListTile(
                        value: 'owner',
                        title: Text('Autónomo'),
                        secondary: RiderBizIcon(Icons.airport_shuttle_outlined),
                      ),
                      RadioListTile(
                        value: 'employee',
                        title: Text('Por cuenta ajena'),
                        secondary: Icon(Icons.badge_outlined),
                      ),
                    ],
                  ),
                ),
                if (_role == 'employee') ...[
                  OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const TeamScreen(
                          presentation: AccountPresentation.employee,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.qr_code),
                    label: const Text('Unirse al equipo'),
                  ),
                  workNote(
                    widget.localReview
                        ? 'El enlace real sigue pendiente. Continuar solo abre la revisión local de Básico.'
                        : 'El autónomo debe escanear y confirmar tu QR para seguir.',
                  ),
                ],
              ],
              if (_step == 6) ...[
                const Text(
                  'Configura el precio acordado por paquete. Podrás modificarlo desde Administrar cuenta.',
                ),
                const SizedBox(height: 16),
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Buscar operador',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) => setState(() => _search = v.toLowerCase()),
                ),
                for (final name in _operators.where(
                  (n) => n.toLowerCase().contains(_search),
                ))
                  WorkPanel(
                    child: Column(
                      children: [
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(name),
                          value: _rates.containsKey(name),
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _rates[name] = {'delivery': '', 'pickup': ''};
                            } else {
                              _rates.remove(name);
                            }
                          }),
                        ),
                        if (_rates.containsKey(name) &&
                            _role != 'employee') ...[
                          TextFormField(
                            key: ValueKey('delivery-$name'),
                            initialValue: _rates[name]!['delivery'],
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Precio por entrega (€)',
                            ),
                            onChanged: (v) => _rates[name]!['delivery'] = v,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            key: ValueKey('pickup-$name'),
                            initialValue: _rates[name]!['pickup'],
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Precio por recogida (€)',
                            ),
                            onChanged: (v) => _rates[name]!['pickup'] = v,
                          ),
                        ],
                        // RB-PUNTO-001: «Entrego en <red>» with one tap.
                        if (_rates.containsKey(name))
                          if (pickupNetworkFor(name) case final network?)
                            PickupNetworkSwitch(network: network,
                              value: _pickupNetworks.contains(network.id),
                              onChanged: (on) => setState(() {
                                on ? _pickupNetworks.add(network.id) : _pickupNetworks.remove(network.id);
                                _draft['pickupNetworks'] = _pickupNetworks.toList()..sort();
                              })),
                      ],
                    ),
                  ),
              ],
              if (_step == 7)
                TerritorySelector(
                  selected: _areas,
                  onChanged: (areas) async {
                    final previous = _areas;
                    final previousDraft = Map<String, dynamic>.from(_draft);
                    setState(() {
                      _areas = areas;
                      _busy = true;
                    });
                    try {
                      await _persist();
                    } catch (_) {
                      _draft
                        ..clear()
                        ..addAll(previousDraft);
                      if (mounted) setState(() => _areas = previous);
                      rethrow;
                    } finally {
                      if (mounted) setState(() => _busy = false);
                    }
                  },
                ),
              if (_step == 8) ...[
                const Text(
                  'Dibuja tus zonas de carga como las tienes habitualmente, con un pasillo de acceso como referencia. Desde tu segunda jornada, RiderBiz comprobará si siguen el orden de reparto.',
                ),
                for (final zone in widget.store.zones)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Color(zone['color'] as int),
                      child: Text(zone['label'] as String),
                    ),
                    title: Text(zone['name'] as String),
                  ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _vehicle,
                  icon: const Icon(Icons.draw_outlined),
                  label: const Text('Revisar y dibujar distribución'),
                ),
                workNote(
                  'Recomendación: hasta 20 paquetes por zona. Tú apruebas la configuración final.',
                ),
              ],
              if (_step == 9) ...[
                WorkPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      workHeading(
                        _role == 'employee'
                            ? 'Por cuenta ajena · Básico'
                            : 'Autónomo · Completo',
                      ),
                      Text(
                        _role == 'employee'
                            ? '9,99 €/mes · IVA incluido\nLo paga el autónomo. Sin prueba gratuita.'
                            : '19,99 €/mes · IVA incluido · precio de referencia\nTres meses de prueba previstos para nuevas altas.',
                      ),
                      workNote(
                        _role == 'employee'
                            ? 'Ruta, gastos propios y resumen de trabajo para tu autónomo.'
                            : 'Contabilidad, informes fiscales, rutas y gestión del equipo.',
                      ),
                    ],
                  ),
                ),
                if (_role != 'employee') ...[
                  _field(_billingName, 'Nombre fiscal de prueba'),
                  _field(_taxId, 'NIF / identificación fiscal de prueba'),
                  _field(_billingAddress, 'Dirección de facturación de prueba'),
                ],
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'He revisado el plan y sus condiciones previstas',
                  ),
                  value: _subscriptionReview,
                  onChanged: (v) =>
                      setState(() => _subscriptionReview = v ?? false),
                ),
                workNote(
                  'Sin pasarela ni cobros. No se pide tarjeta ni se emite una factura ficticia. El alta real exige confirmar la contratación mediante el servicio de pagos.',
                ),
              ],
              if (_step == 10) ...[
                WorkPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Perfil: ${widget.store.name}'),
                      Text(
                        _role == 'employee'
                            ? 'Cuenta: Básico · revisión local'
                            : 'Cuenta: Completo · revisión local',
                      ),
                      Text('Operadores: ${_rates.keys.join(', ')}'),
                      Text('Áreas: ${_areas.length}'),
                      Text('Zonas de carga: ${widget.store.zones.length}'),
                    ],
                  ),
                ),
                for (final index in [4, 5, 6, 7, 8, 9])
                  TextButton(
                    onPressed: () => setState(() => _step = index),
                    child: Text('Revisar paso $index'),
                  ),
                workNote(
                  'Guardar conserva tu configuración local y abre tu Dashboard. No crea una cuenta ni una suscripción real.',
                ),
              ],
              if (_step == 0) ...[
                TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (context) => RiderBizGradientAlertDialog(
                      title: const Text('Acceder a tu cuenta'),
                      content: const Text(
                        'Acceso mediante contraseña y huella digital. La conexión a cuentas reales sigue pendiente. Si tienes una configuración local guardada, se recuperará al abrir RiderBiz.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Entendido'),
                        ),
                      ],
                    ),
                  ),
                  child: const Text('Ya tengo cuenta'),
                ),
                TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (context) => RiderBizGradientAlertDialog(
                      title: const Text('Privacidad'),
                      content: const Text(
                        'En esta revisión los datos se conservan en el dispositivo. La foto es opcional. No introduzcas datos bancarios. Los textos legales de producción y los servicios de cuenta deben conectarse antes del alta real.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cerrar'),
                        ),
                      ],
                    ),
                  ),
                  child: const Text('Privacidad'),
                ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('setup-next'),
                onPressed: _busy ? null : _next,
                child: Text(
                  _busy
                      ? 'Guardando…'
                      : _step == 0
                      ? 'Crear cuenta'
                      : _step == 10
                      ? 'Guardar y empezar'
                      : _step == 2 && widget.localReview
                      ? 'Continuar revisión local'
                      : 'Continuar',
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
