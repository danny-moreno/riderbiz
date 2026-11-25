import '../operator_identification/operator_evidence.dart' show shownOperator;
import '../postal/address_pattern.dart';
import 'package:flutter/material.dart';

import '../../theme/riderbiz_truck_icon.dart';

import '../../theme/riderbiz_palette.dart';
import '../../theme/riderbiz_gradient_surfaces.dart';
import 'workspace_components.dart';

class PendingPackagesButton extends StatelessWidget {
  const PendingPackagesButton({required this.count, required this.onPressed,
    this.anchorKey, super.key});
  final int count;
  final VoidCallback? onPressed;
  final GlobalKey? anchorKey;

  @override
  Widget build(BuildContext context) {
    final colors = RiderBizColors.of(context);
    final foreground = Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      width: 64,
      child: Tooltip(
        message: 'Pendientes: $count paquetes para intentar más tarde',
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(padding: EdgeInsets.zero,
              minimumSize: const Size(48, 48), foregroundColor: foreground),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TweenAnimationBuilder<double>(
              key: ValueKey(count),
              tween: Tween<double>(begin: count > 0 ? 1.12 : 1, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero : const Duration(milliseconds: 220),
              builder: (_, value, child) => Transform.scale(scale: value, child: child),
              child: Badge(
                label: Text('$count'),
                backgroundColor: colors.pending,
                textColor: Theme.of(context).colorScheme.surface,
                child: SizedBox(key: anchorKey, width: 26, height: 26,
                  child: Stack(clipBehavior: Clip.none, children: [
                    const Icon(Icons.inventory_2_outlined, size: 23),
                    Positioned(right: -2, bottom: -1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.schedule_outlined, size: 13, color: colors.pending),
                      )),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 2),
            const FittedBox(child: Text('Pendientes', style: TextStyle(fontSize: 10))),
          ]),
        ),
      ),
    );
  }
}

/// The dialog stays open on write failure. Success is acknowledged only after
/// persistence, and the caller then removes the card from the pending list.
/// What tells the packages of one stop apart for the rider: the portal and
/// the floor/door of its address («Portal 7 · 1D»). Internal ids such as
/// «OCR-…» are never shown (no value for the rider, data minimisation).
/// [withOperator] is false on a stop card when every package of the stop
/// belongs to the same operator: the name would repeat with no value.
String parcelTitle(Map<String, dynamic> job, {bool withOperator = true}) {
  final p = addressPattern('${job['address'] ?? ''}');
  // The last-mile operator, with its origin when printed («GLS (Logisfashion)»).
  final operator = shownOperator('${job['visibleBrand'] ?? job['carrierName'] ?? ''}');
  return [
    if (p.portal.isEmpty) 'Paquete' else 'Portal ${p.portal}',
    if (p.portal.isNotEmpty && p.floor.isNotEmpty)
      doubtfulFloor(p.floor) == null ? p.floor : '${p.floor} (revisa el piso: ¿${doubtfulFloor(p.floor)}?)',
    if (withOperator && operator.isNotEmpty) operator,
  ].join(' · ');
}

/// The operator as shown on the delivery card: «· elegido» (marked by the
/// rider) changes nothing at the door and is left out there; it stays saved
/// and shown in the reading and the reports.
String parcelOperator(Map<String, dynamic> job) =>
    shownOperator('${job['visibleBrand'] ?? job['carrierName'] ?? ''}')
        .replaceAll(RegExp(r'\s*·\s*elegido$'), '');

/// True when the packages of one stop belong to more than one operator, so
/// each card must name its own. The origin («(Logisfashion)») and how it was
/// identified («· elegido») do not make a different operator.
bool severalOperators(Iterable<Map<String, dynamic>> jobs) => {
  for (final job in jobs)
    shownOperator('${job['visibleBrand'] ?? job['carrierName'] ?? ''}')
        .replaceAll(RegExp(r'\s*·\s*elegido$'), '')
        .replaceAll(RegExp(r'\s*\(.*\)$'), '')
        .trim().toLowerCase(),
}.length > 1;

class ParcelConfirmationDialog extends StatefulWidget {
  const ParcelConfirmationDialog({required this.title, required this.message,
    required this.onConfirm, this.confirmLabel = 'Confirmar', this.successLabel,
    this.onReturn, this.job, super.key});
  final String title, message, confirmLabel;
  final String? successLabel;
  final Future<void> Function() onConfirm;
  final Future<void> Function()? onReturn;
  final Map<String, dynamic>? job;

  @override
  State<ParcelConfirmationDialog> createState() => _ParcelConfirmationDialogState();
}

class _ParcelConfirmationDialogState extends State<ParcelConfirmationDialog> {
  bool _saving = false, _saved = false;
  String? _error;

  Future<void> _save(bool returned) async {
    if (_saving) return;
    setState(() { _saving = true; _error = null; });
    try {
      await (returned ? widget.onReturn!() : widget.onConfirm());
      if (!mounted) return;
      if (!returned && widget.successLabel != null) {
        if (!MediaQuery.disableAnimationsOf(context)) {
          setState(() => _saved = true);
          return; // The check animation closes the saved dialog on completion.
        }
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'No se pudo guardar. Reintenta; el paquete sigue pendiente.';
        });
      }
    }
  }

  Widget _reviewDialog(BuildContext context) {
    final theme = Theme.of(context);
    final colors = RiderBizColors.of(context);
    final pickup = widget.job?['kind'] == 'pickup';
    final success = _ClosureDecision(
      buttonKey: const Key('confirm-parcel-result'),
      label: _saving ? 'Guardando…' : widget.confirmLabel,
      icon: Icons.check_circle_outline,
      accent: colors.delivered,
      onPressed: _saving ? null : () => _save(false),
    );
    final returned = _ClosureDecision(
      buttonKey: const Key('closure-return-to-operator'),
      label: 'Intentar otro día',
      icon: Icons.assignment_return_outlined,
      accent: colors.pending,
      onPressed: _saving ? null : () => _save(true),
    );
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 440),
      backgroundColor: theme.colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(namesRoute: true,
              child: Text(widget.title, style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600))),
            const SizedBox(height: 20),
            if (widget.job case final job?)
              ParcelIdentityCard(job: job),
            const SizedBox(height: 16),
            const Text('Confirma cómo terminó este servicio.'),
            const SizedBox(height: 16),
            LayoutBuilder(builder: (context, box) {
              if (MediaQuery.textScalerOf(context).scale(16) > 23 || box.maxWidth < 240) {
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [success, const SizedBox(height: 12), returned]);
              }
              return IntrinsicHeight(child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [Expanded(child: success), const SizedBox(width: 12),
                  Expanded(child: returned)],
              ));
            }),
            const SizedBox(height: 12),
            Text(pickup
                ? 'Otro día: la recogida vuelve al operador para su reasignación; no se programa una fecha.'
                : 'Otro día: el paquete vuelve al operador; no se programa una fecha.',
              style: theme.textTheme.bodySmall),
            if (_error case final error?) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(error,
                style: TextStyle(color: theme.colorScheme.error))),
            ],
            const SizedBox(height: 20),
            OutlinedButton.icon(
              key: const Key('closure-back-to-delivery'),
              onPressed: _saving ? null : () => Navigator.pop(context, false),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Volver al reparto', textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: widget.onReturn != null && !_saved
        ? _reviewDialog(context)
        : RiderBizGradientAlertDialog(
      title: Text(_saved ? widget.successLabel! : widget.title),
      content: _saved
          ? Semantics(liveRegion: true, label: widget.successLabel,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: .85, end: 1),
                duration: const Duration(milliseconds: 400),
                onEnd: () { if (mounted && _saved) Navigator.pop(context, true); },
                builder: (_, value, child) => Transform.scale(scale: value, child: child),
                child: Icon(Icons.check_circle_outline, size: 56,
                    color: RiderBizColors.of(context).delivered),
              ))
          : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(widget.message), if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ]]),
      actions: _saved ? const [] : [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: Text(widget.onReturn == null ? 'Cancelar' : 'Volver al reparto')),
        if (widget.onReturn != null)
          OutlinedButton.icon(
            key: const Key('closure-return-to-operator'),
            onPressed: _saving ? null : () => _save(true),
            icon: const Icon(Icons.assignment_return_outlined),
            label: const Text('Intentar otro día'),
          ),
        FilledButton(
          key: const Key('confirm-parcel-result'),
          onPressed: _saving ? null : () => _save(false),
          child: Text(_saving ? 'Guardando…' : widget.confirmLabel),
        ),
      ],
    ),
  );
}

class _ClosureDecision extends StatelessWidget {
  const _ClosureDecision({required this.buttonKey, required this.label,
    required this.icon, required this.accent, required this.onPressed});
  final Key buttonKey;
  final String label;
  final IconData icon;
  final Color accent;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return OutlinedButton(
      key: buttonKey,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 100),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        backgroundColor: Color.alphaBlend(accent.withValues(alpha: .12), scheme.surface),
        foregroundColor: scheme.onSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ).copyWith(side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(color: RiderBizColors.of(context).focus, width: 2);
        }
        return BorderSide(color: states.contains(WidgetState.disabled)
            ? scheme.outlineVariant : accent);
      })),
      onPressed: onPressed,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: onPressed == null ? scheme.onSurface.withValues(alpha: .38) : accent,
          size: 28),
        const SizedBox(height: 8),
        Text(label, textAlign: TextAlign.center),
      ]),
    );
  }
}

/// Keep the location prominent and the complete identifier available to
/// accessibility and long press, without wrapping an OCR hash over the card.
class ParcelIdentityCard extends StatelessWidget {
  const ParcelIdentityCard({required this.job, this.onRetry, super.key});
  final Map<String, dynamic> job;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = RiderBizColors.of(context);
    final scheme = theme.colorScheme;
    final pickup = job['kind'] == 'pickup';
    final id = '${job['id']}';
    final shortId = id.length > 20 ? '…${id.substring(id.length - 8)}' : id;
    final address = (job['address'] as String?)?.trim();
    final title = address == null || address.isEmpty
        ? (pickup ? 'Recogida pendiente' : 'Entrega pendiente') : address;
    final attempted = ['absent', 'not_collected'].contains(job['status']);
    final status = attempted ? (pickup ? 'No recogido' : 'No entregado') : 'Pendiente';
    final tone = theme.brightness == Brightness.dark ? .12 : .07;
    return DecoratedBox(
      key: ValueKey('pending-identity-${job['id']}'),
      decoration: BoxDecoration(
        border: Border.all(color: colors.finance.withValues(alpha: .35)),
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color.alphaBlend(colors.finance.withValues(alpha: tone), scheme.surface),
            scheme.surface]),
      ),
      child: Padding(padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 2, right: 12),
              child: Icon(Icons.inventory_2_outlined, color: colors.finance)),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              // The operator of the package («Ecoscooting (Cainiao)»), never an
              // internal identifier: it has no value for the rider.
              Text(shownOperator('${job['visibleBrand'] ?? job['carrierName'] ?? 'Operador sin identificar'}'),
                key: ValueKey('pending-operator-${job['id']}'),
                style: theme.textTheme.bodySmall),
            ])),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _ParcelBadge(label: 'Zona ${job['zone'] ?? '—'}',
              color: colors.finance, icon: Icons.local_shipping_outlined),
            _ParcelBadge(label: onRetry == null ? status : '$status · Reintento pendiente',
              color: colors.pending, icon: Icons.schedule_outlined),
          ]),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              key: ValueKey('retry-job-${job['id']}'),
              onPressed: onRetry,
              icon: const Icon(Icons.replay),
              label: const Text('Reintentar'),
            ),
          ],
        ]),
      ),
    );
  }
}

class _ParcelBadge extends StatelessWidget {
  const _ParcelBadge({required this.label, required this.color, required this.icon});
  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Color.alphaBlend(color.withValues(alpha: .09), Theme.of(context).colorScheme.surface),
      border: Border.all(color: color.withValues(alpha: .65)),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      RiderBizIcon(icon, size: 16, color: color),
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: TextStyle(fontSize: 12, color: color))),
    ]),
  );
}

/// Delivery and pickup told apart at a glance (colour rules v1.1), never by
/// colour alone: the word and its icon always go with it. The card surface
/// shades towards aqua for a delivery and towards Volt lime for a pickup, the
/// soft brand gradients of RB-UI-013.3. Green, amber and blue stay for the
/// delivered / pending / other-day states.
class _ParcelActionSurface extends StatelessWidget {
  const _ParcelActionSurface({required this.pickup, required this.child, this.panelKey});
  final bool pickup;
  final Widget child;
  final Key? panelKey;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Intermediate tint between proposals 1 and 2 (Danny, 25-11-2026): the
    // whole card is tinted with a side stripe, so the type reads at a glance.
    // Text contrast: #F7F8FC on the dark tints ≥ 9:1, #080F27 on the light
    // tints ≥ 15:1.
    final (start, end, border, stripe) = switch ((pickup, dark)) {
      (false, true) => (const Color(0xFF082A4A), const Color(0xFF07435E),
          RiderBizColors.financeDark.withValues(alpha: .7), RiderBizColors.financeDark.withValues(alpha: .85)),
      (true, true) => (const Color(0xFF192B37), const Color(0xFF2E4533),
          RiderBizPalette.volt.withValues(alpha: .72), RiderBizPalette.volt.withValues(alpha: .85)),
      (false, false) => (const Color(0xFFEBFAF8), const Color(0xFFCDF1ED),
          const Color(0xFF40A49A), RiderBizColors.financeLight),
      (true, false) => (const Color(0xFFF8FEEB), const Color(0xFFEBFAC6),
          const Color(0xFF9AC042), RiderBizPalette.volt),
    };
    return Container(
      key: panelKey,
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [start, end]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 1.25),
      ),
      child: Stack(children: [
        Positioned(left: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(color: stripe)),
        Padding(padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
          child: Material(color: Colors.transparent, child: child)),
      ]),
    );
  }
}

/// Dark: Entrega in aqua #00F0F0, Recogida in Volt lime. Light: the word in
/// navy ink (aqua on the light tint stays under 4.5:1; Volt text is never used
/// on light surfaces), the icon keeps the deep aqua or Midnight colour.
class _ParcelActionLabel extends StatelessWidget {
  const _ParcelActionLabel({required this.pickup, super.key});
  final bool pickup;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = dark ? (pickup ? RiderBizPalette.volt : RiderBizColors.financeDark)
        : RiderBizPalette.navyInk;
    final iconColor = dark ? color
        : (pickup ? RiderBizPalette.midnight : RiderBizColors.financeLight);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(pickup ? Icons.file_download_outlined : Icons.file_upload_outlined, size: 18, color: iconColor),
      const SizedBox(width: 6),
      Flexible(child: Text(pickup ? 'Recogida' : 'Entrega',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color))),
    ]);
  }
}

class ParcelActionCard extends StatefulWidget {
  const ParcelActionCard({required this.job, required this.observations,
    required this.onResult, required this.onHandled, this.showOperator = true,
    super.key});
  final Map<String, dynamic> job;
  /// Shown only when the stop has packages of more than one operator.
  final bool showOperator;
  final Widget observations;
  final Future<bool> Function(String outcome, GlobalKey source) onResult;
  final VoidCallback onHandled;

  @override
  State<ParcelActionCard> createState() => _ParcelActionCardState();
}

class _ParcelActionCardState extends State<ParcelActionCard>
    with SingleTickerProviderStateMixin {
  final _source = GlobalKey();
  late final _removal = AnimationController(vsync: this,
      duration: const Duration(milliseconds: 180), value: 1);
  bool _busy = false;

  @override
  void dispose() { _removal.dispose(); super.dispose(); }

  Future<void> _act(String outcome) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final saved = await widget.onResult(outcome, _source);
      if (!mounted) return;
      if (saved) {
        if (!MediaQuery.disableAnimationsOf(context)) {
          try {
            await _removal.reverse().orCancel;
          } catch (_) {
            return; // The sheet was dismissed during its visual removal.
          }
        }
        if (mounted) widget.onHandled();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pickup = widget.job['kind'] == 'pickup';
    final colors = RiderBizColors.of(context);
    final operator = parcelOperator(widget.job);
    return SizeTransition(sizeFactor: _removal, alignment: Alignment.topCenter,
      child: FadeTransition(opacity: _removal,
        child: _ParcelActionSurface(
          panelKey: _source,
          pickup: pickup,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Most useful first: what to do (and, top right, the operator
            // when the stop mixes several), where in the building, then where
            // it is in the van.
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _ParcelActionLabel(key: ValueKey('parcel-action-${widget.job['id']}'), pickup: pickup),
              const SizedBox(width: 8),
              // Takes the rest of the row and sits against the right edge.
              if (widget.showOperator && operator.isNotEmpty)
                Expanded(child: Text(operator, key: ValueKey('parcel-operator-${widget.job['id']}'),
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, height: 1.1))),
            ]),
            const SizedBox(height: 6),
            Text(parcelTitle(widget.job, withOperator: false),
                key: ValueKey('parcel-place-${widget.job['id']}'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            Text('Zona ${widget.job['zone'] ?? '—'}', key: ValueKey('parcel-zone-${widget.job['id']}'),
                style: TextStyle(color: RiderBizPalette.of(context).muted)),
            const SizedBox(height: 12),
            IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: OutlinedButton(
                key: ValueKey('deliver-job-${widget.job['id']}'),
                onPressed: _busy ? null : () => _act(pickup ? 'collected' : 'delivered'),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.check_circle_outline, color: colors.delivered),
                  Text(pickup ? 'Recogido' : 'Entregado', textAlign: TextAlign.center),
                ]),
              )),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton(
                key: ValueKey('fail-job-${widget.job['id']}'),
                onPressed: _busy ? null : () => _act(pickup ? 'not_collected' : 'absent'),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.schedule_outlined, color: colors.pending),
                  Text(pickup ? 'No recogido' : 'No entregado', textAlign: TextAlign.center),
                ]),
              )),
            ])),
            ExpansionTile(title: const Text('Observaciones'),
              tilePadding: EdgeInsets.zero,
              children: [widget.observations],
            ),
          ]),
        ),
      ),
    );
  }
}
