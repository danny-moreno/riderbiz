import '../../theme/riderbiz_more_menu.dart';
import 'package:riderbiz_mobile/theme/riderbiz_gradient_surfaces.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import '../../theme/riderbiz_action_spacing.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../theme/riderbiz_logo.dart';
import '../../theme/riderbiz_palette.dart';
import '../simulation/simulation_scope.dart';
import '../workspace/team_accounts.dart';
import '../workspace/workspace_store.dart';
import 'team_roster.dart';
import 'team_pairing.dart';

enum AccountPresentation { owner, employee }

/// Presentation is not authorization; the gateway must verify membership/role.
class TeamScreen extends StatefulWidget {
  const TeamScreen({
    required this.presentation,
    this.gateway,
    this.readQr,
    this.simulation = false,
    this.extraChildren = const [],
    this.store,
    this.initialDate,
    this.onAlerts,
    super.key,
  });
  final AccountPresentation presentation;
  final WorkspaceStore? store;
  final DateTime? initialDate;
  final VoidCallback? onAlerts;
  final bool simulation;
  final List<Widget> extraChildren;
  final TeamPairingGateway? gateway;
  final Future<String?> Function(BuildContext)? readQr;
  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  bool _busy = false;
  String? _message;
  TeamJoinTicket? _ticket;
  Timer? _expiry;

  @override
  void dispose() {
    _expiry?.cancel();
    super.dispose();
  }

  Future<void> _join() async {
    if (_busy) { return; }
    if (widget.gateway == null) {
      setState(
        () => _message =
            'Enlace pendiente de activar el servicio de cuentas. '
            'No se ha generado ningún enlace ni cargo.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
      _ticket = null;
    });
    try {
      if (widget.presentation == AccountPresentation.employee) {
        final ticket = await widget.gateway!.issueWorkerTicket();
        if (!mounted) return;
        final remaining = ticket.expiresAt.difference(DateTime.now().toUtc());
        if (remaining <= Duration.zero ||
            remaining > const Duration(minutes: 5)) {
          throw StateError('Invalid expiration');
        }
        _expiry?.cancel();
        setState(() => _ticket = ticket);
        _expiry = Timer(remaining, () {
          if (mounted) {
            setState(() {
              _ticket = null;
              _message = 'El QR ha caducado. Genera uno nuevo.';
            });
          }
        });
      } else {
        final value = widget.readQr != null
            ? await widget.readQr!(context)
            : await Navigator.of(context).push<String>(
                MaterialPageRoute(builder: (_) => const _WorkerQrReader()),
              );
        if (value == null || !mounted) return;
        final preview = await widget.gateway!.previewWorker(
          TeamJoinTicket.parseQr(value),
        );
        if (!mounted) return;
        if (!preview.expiresAt.isAfter(DateTime.now().toUtc())) {
          throw StateError('Expired ticket');
        }
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => RiderBizGradientAlertDialog(
            scrollable: true,
            title: const Text('Confirmar trabajador'),
            content: Text(
              '¿Quieres agregar a ${preview.workerName} a tu equipo? '
              'La cuenta básica cuesta 9,99 €/mes, IVA incluido, a cargo del autónomo, '
              'sin prueba gratuita. Este enlace no autoriza un cobro.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Confirmar enlace'),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
        await widget.gateway!.confirmWorker(preview.requestId);
        if (mounted) {
          setState(
            () => _message = widget.simulation
                ? 'Trabajador agregado al equipo de prueba.'
                : 'Trabajador enlazado con la confirmación del servicio.',
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'No se pudo completar el enlace. '
              'Comprueba la conexión y genera un QR nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.presentation != AccountPresentation.owner) {
      return _employeeScreen(context);
    }
    final store = widget.store;
    return store == null ? _ownerScreen(context)
      : AnimatedBuilder(animation: store, builder: (context, _) => _ownerScreen(context));
  }

  Future<void> _information() async {
    await showDialog<void>(context: context, builder: (context) => RiderBizGradientAlertDialog(
      scrollable: true, title: const Text('Información del equipo'),
      content: SizedBox(width: 360, child: Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Escanea el QR del repartidor y confirma el vínculo.'),
          ...widget.extraChildren,
          if (widget.gateway == null) const Padding(padding: EdgeInsets.only(top: 12),
            child: Text('La vinculación entre cuentas reales está pendiente de activar el servicio.')),
        ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
    ));
  }

  Widget _ownerScreen(BuildContext context) {
    final colors = RiderBizColors.of(context);
    final store = widget.store;
    final team = store == null ? TeamAccounts.unavailable() : TeamAccounts.read(store);
    final globalSimulation = SimulationScope.maybeOf(context)?.active == true;
    return Scaffold(
      key: const Key('team-owner-screen'),
      appBar: AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context), automaticallyImplyLeading: widget.onAlerts == null,
        titleSpacing: RiderBizHeader.titleSpacing, title: RiderBizHeaderLogo(backgroundColor: Theme.of(context).colorScheme.surface),
        actions: [

          if (widget.onAlerts case final openAlerts?) IconButton(tooltip: 'Avisos',
            onPressed: _busy ? null : openAlerts, icon: Icon(Icons.notifications_outlined, color: Theme.of(context).colorScheme.onSurface)),
          RiderBizMoreMenu(enabled: !_busy, items: [PopupMenuItem(value: _information, child: const Text('Información del equipo'))]),
        ]),
      body: ListView(key: const Key('team-roster-list'), padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), children: [
        Text('Equipo', textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 26, fontWeight: FontWeight.w700, height: 1.2)),
        if (widget.simulation && !globalSimulation) Center(child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), margin: const EdgeInsets.only(top: 8),
          decoration: BoxDecoration(color: colors.finance.withValues(alpha: .15), borderRadius: BorderRadius.circular(20)),
          child: const Text('SIMULACIÓN · DATOS FICTICIOS', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)))),
        const SizedBox(height: 12),
        const Text('Personas y furgonetas, conectadas.', textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, height: 1.3)),
        const SizedBox(height: 10),
        TeamRoster(team: team, date: widget.initialDate ?? DateTime.now(), enabled: !_busy),
        if (_message != null) Padding(padding: const EdgeInsets.symmetric(vertical: 10),
          child: Semantics(liveRegion: true, child: Text(_message!, key: const Key('team-message')))),
      ]),
      bottomNavigationBar: SafeArea(top: false, bottom: RiderBizActionSpacing.safeAreaBottom(context), child: Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, RiderBizActionSpacing.bottom(context)),
        child: Tooltip(message: 'Escanea el QR del repartidor y confirma el vínculo.',
          child: FilledButton.icon(key: const Key('team-add-driver'), onPressed: _busy ? null : _join,
            icon: const Icon(Icons.add),
            style: FilledButton.styleFrom(textStyle: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 14)),
            label: Text(_busy ? 'Conectando…' : 'Añadir repartidor'))))),
    );
  }

  Widget _employeeScreen(BuildContext context) => Scaffold(
    appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context),
      centerTitle: true,
      title: Text(
        widget.presentation == AccountPresentation.owner
            ? 'Equipo'
            : 'Unirse al equipo',
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(
          widget.presentation == AccountPresentation.owner
              ? Icons.groups_outlined
              : Icons.qr_code_2,
          size: 64,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text(
          widget.presentation == AccountPresentation.owner
              ? 'Tu equipo, conectado.'
              : 'Conecta tu trabajo con tu equipo.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          widget.presentation == AccountPresentation.owner
              ? 'Escanea el QR que el trabajador genera en su cuenta básica y confirma el enlace.'
              : 'Genera tu QR para que el autónomo lo escanee desde Equipo > Añadir repartidor. '
                    'La cuenta básica envía tus resúmenes de trabajo y gastos al autónomo.',
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _busy ? null : _join,
          icon: Icon(
            widget.presentation == AccountPresentation.owner
                ? Icons.qr_code_scanner
                : Icons.qr_code,
          ),
          label: Text(
            _busy
                ? 'Conectando…'
                : widget.presentation == AccountPresentation.owner
                ? 'Añadir repartidor'
                : (widget.simulation
                      ? 'Generar QR de prueba'
                      : 'Generar mi QR'),
          ),
        ),
        if (_ticket != null) ...[
          const SizedBox(height: 24),
          Center(
            child: Semantics(
              label: 'QR temporal para unirse al equipo',
              child: QrImageView(
                data: _ticket!.qrValue,
                size: 240,
                backgroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'QR temporal de un solo uso. Mostrarlo no confirma el enlace ni autoriza pagos.',
          ),
        ],
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Semantics(liveRegion: true, child: Text(_message!)),
          ),
        ...widget.extraChildren,
        if (widget.gateway == null)
          const Padding(
            padding: EdgeInsets.only(top: 20),
            child: Text('Validación entre dos cuentas reales pendiente.'),
          ),
      ],
    ),
  );
}

class _WorkerQrReader extends StatefulWidget {
  const _WorkerQrReader();
  @override
  State<_WorkerQrReader> createState() => _WorkerQrReaderState();
}

class _WorkerQrReaderState extends State<_WorkerQrReader> {
  late final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _done = false;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context), title: const Text('Escanear QR del trabajador')),
    body: MobileScanner(
      controller: _controller,
      onDetect: (capture) {
        if (_done) return;
        for (final barcode in capture.barcodes) {
          final raw = barcode.rawValue;
          if (raw == null) continue;
          try {
            TeamJoinTicket.parseQr(raw);
          } on FormatException {
            continue;
          }
          _done = true;
          _controller.stop();
          Navigator.pop(context, raw);
          break;
        }
      },
    ),
  );
}
