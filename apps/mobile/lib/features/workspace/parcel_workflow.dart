import 'stop_code.dart';
import '../operator_identification/operator_evidence.dart' show shownOperator;
import '../operator_identification/pickup_networks.dart';
import 'parcel_observations.dart';
import '../postal/address_pattern.dart';
import 'package:flutter/material.dart';

import '../../theme/riderbiz_truck_icon.dart';

import '../../theme/riderbiz_palette.dart';
import '../../theme/riderbiz_gradient_surfaces.dart';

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
  const ParcelIdentityCard({required this.job, this.onRetry, this.retryMarked = false, this.onDelivered,
    this.onNotDelivered, this.network, this.onNetwork, super.key});
  final Map<String, dynamic> job;
  /// RB-PUNTO-001 (Danny, 02/12/2026): «Reintentar» takes the package back
  /// into the route optimiser. It replaces «No entregado · Reintento
  /// pendiente» on the card of a package left for later.
  final VoidCallback? onRetry;

  /// Danny, 05-12-2026: marked with «Reintentar»; it goes back to the route
  /// when the list closes, all together, with one question to optimise.
  final bool retryMarked;
  /// One tap each, they only confirm their own result: delivered, left at
  /// the operator's pickup point ([network]) or not delivered (back to the
  /// operator).
  final VoidCallback? onDelivered, onNotDelivered, onNetwork;
  final PickupNetwork? network;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = RiderBizColors.of(context);
    final scheme = theme.colorScheme;
    final pickup = job['kind'] == 'pickup';
    final address = (job['address'] as String?)?.trim();
    final title = address == null || address.isEmpty
        ? (pickup ? 'Recogida pendiente' : 'Entrega pendiente') : address;
    final attempted = ['absent', 'not_collected'].contains(job['status']);
    final status = attempted ? (pickup ? 'No recogido' : 'No entregado') : 'Pendiente';
    final tone = theme.brightness == Brightness.dark ? .12 : .07;
    final id = job['id'];
    var labelSize = 13.5; // shared by the three labels, set from the width below
    Widget result(String key, IconData icon, Color color, String label, VoidCallback onPressed) =>
        Expanded(child: OutlinedButton(
          key: ValueKey('$key-$id'),
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
              minimumSize: const Size(48, 64)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: color),
            const SizedBox(height: 2),
            // Always one line (Danny, 03/12/2026): it shrinks instead of wrapping.
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1,
                softWrap: false, textAlign: TextAlign.center,
                style: TextStyle(fontSize: labelSize, height: 1.15))),
          ]),
        ));
    // Same layout with or without a network (Danny, 03/12/2026): three equal
    // places, «Entregado» always left and «No entregado» always right.
    final hasResults = onDelivered != null || onNotDelivered != null;
    List<Widget> resultsFor(double size) { labelSize = size; return !hasResults ? <Widget>[] : [
      if (onDelivered case final delivered?)
        result('pending-deliver', Icons.check_circle_outline, colors.delivered,
            pickup ? 'Recogido' : 'Entregado', delivered)
      else const Spacer(),
      if (!pickup && network != null && onNetwork != null)
        result('pending-point', Icons.storefront_outlined, colors.finance, network!.button, onNetwork!)
      else const Spacer(),
      if (onNotDelivered case final failed?)
        result('pending-fail', Icons.highlight_off, colors.pending,
            pickup ? 'No recogido' : 'No entregado', failed)
      else const Spacer(),
    ]; }
    // One size for the three labels (Danny, 03/12/2026: always one line): the
    // longest label must fit in a third of the narrowest card, the one inside
    // the closing review dialog (screen minus 88 dp of margins).
    final third = (MediaQuery.sizeOf(context).width - 88 - 16) / 3 - 10;
    final longest = TextPainter(text: TextSpan(text: pickup ? 'No recogido' : 'No entregado',
        style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13.5)),
        textDirection: TextDirection.ltr, textScaler: MediaQuery.textScalerOf(context))..layout();
    final results = resultsFor(third <= 0 ? 11
        : (13.5 * (third / longest.width).clamp(0.0, 1.0)).clamp(11.0, 13.5));
    longest.dispose();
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
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            _ParcelBadge(label: '${stopCodeLabel(job) == null ? '' : '${stopCodeLabel(job)} · '}Zona ${job['zone'] ?? '—'}',
              color: colors.finance, icon: Icons.local_shipping_outlined),
            if (onRetry == null)
              _ParcelBadge(label: status, color: colors.pending, icon: Icons.schedule_outlined)
            else
              Semantics(button: true, selected: retryMarked,
                label: retryMarked ? 'Vuelve a la ruta. Toca para deshacer' : 'Reintentar: vuelve a la ruta',
                child: InkWell(
                  key: ValueKey('retry-job-${job['id']}'),
                  onTap: onRetry,
                  borderRadius: BorderRadius.circular(14),
                  child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48),
                    child: Center(widthFactor: 1, child: ExcludeSemantics(child: retryMarked
                        ? _ParcelBadge(label: 'Vuelve a la ruta ✓', color: colors.delivered, icon: Icons.check)
                        : _ParcelBadge(label: 'Reintentar', color: colors.pending, icon: Icons.replay)))),
                )),
          ]),
          if (results.isNotEmpty) ...[
            const SizedBox(height: 14),
            if (MediaQuery.textScalerOf(context).scale(14) > 21)
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, button) in results.whereType<Expanded>().indexed) ...[
                  if (i > 0) const SizedBox(height: 8),
                  Row(children: [button]),
                ],
              ])
            else
              IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, button) in results.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  button,
                ],
              ])),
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
  const _ParcelActionSurface({required this.pickup, required this.child, this.panelKey,
      this.walk = false});
  final bool pickup;
  /// In a group on foot: border and stripe in the group's own colour.
  final bool walk;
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
    final walkColor = RiderBizPalette.walk(context);
    return Container(
      key: panelKey,
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [start, end]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: walk ? walkColor : border, width: walk ? 2 : 1.25),
      ),
      child: Stack(children: [
        Positioned(left: 0, top: 0, bottom: 0, width: walk ? 6 : 4,
            child: ColoredBox(color: walk ? walkColor : stripe)),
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

/// «Desagrupar» when the package's portal is in a group on foot, «Agrupar»
/// when it can go back to one.
typedef ParcelWalkToggle = ({bool grouped, VoidCallback onPressed});

class ParcelActionCard extends StatefulWidget {
  const ParcelActionCard({required this.job, required this.observations,
    required this.onResult, required this.onHandled, this.showOperator = true,
    this.walkToggle, this.walk, this.floor, super.key});
  final Map<String, dynamic> job;
  /// Shown only when the stop has packages of more than one operator.
  final bool showOperator;
  final Widget observations;
  final Future<bool> Function(String outcome, GlobalKey source) onResult;
  final VoidCallback onHandled;

  /// Danny, 05-12-2026: one touch takes the package's portal out of its group
  /// on foot («Desagrupar») or puts it back («Agrupar»); null when neither
  /// applies.
  final ParcelWalkToggle? walkToggle;

  /// Danny, 05-12-2026: the group colour stays on the last package of a
  /// group on foot until it is resolved, though the group no longer counts
  /// (one portal left). Null: grouped while [walkToggle] says so.
  final bool? walk;

  /// Danny, 05-12-2026: every pending delivery of the same portal and floor
  /// in one card ([job] is the first). One touch resolves them all, and each
  /// package is still saved, and paid, on its own.
  final List<Map<String, dynamic>>? floor;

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
    final all = widget.floor ?? [widget.job];
    final many = all.length > 1;
    final operators = <String, int>{};
    for (final job in all) {
      operators.update(parcelOperator(job), (n) => n + 1, ifAbsent: () => 1);
    }
    // One operator: its name. Several: how many of each («1 GLS · 1 SEUR»).
    final operator = operators.length == 1 ? operators.keys.single
        : operators.entries.map((e) => '${e.value} ${e.key}').join(' · ');
    final codes = [for (final job in all) ?stopCodeLabel(job, all)];
    return SizeTransition(sizeFactor: _removal, alignment: Alignment.topCenter,
      child: FadeTransition(opacity: _removal,
        child: _ParcelActionSurface(
          panelKey: _source,
          pickup: pickup,
          walk: widget.walk ?? widget.walkToggle?.grouped == true,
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
            // Where in the building on the left; on the right, level with it,
            // the group on foot (Danny, 05-12-2026), drawn like the actions
            // below, in the column of «No entregado».
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${parcelTitle(widget.job, withOperator: false)}'
                    '${many ? ' · ${all.length} paquetes' : ''}',
                    key: ValueKey('parcel-place-${widget.job['id']}'),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                Text('${many ? codes.map((c) => '$c · ').join() : stopCodeLabel(widget.job) == null ? '' : '${stopCodeLabel(widget.job)} · '}Zona ${widget.job['zone'] ?? '—'}', key: ValueKey('parcel-zone-${widget.job['id']}'),
                    style: TextStyle(color: RiderBizPalette.of(context).muted)),
              ])),
              if (widget.walkToggle case final toggle?) ...[
                const SizedBox(width: 10),
                // Same column as «No entregado» below.
                Expanded(child: OutlinedButton(
                  key: ValueKey('parcel-walk-${widget.job['id']}'),
                  onPressed: _busy ? null : toggle.onPressed,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(toggle.grouped ? Icons.call_split : Icons.call_merge,
                        color: colors.finance, size: 20),
                    Text(toggle.grouped ? 'Desagrupar' : 'Agrupar', textAlign: TextAlign.center),
                  ]),
                )),
              ],
            ]),
            const SizedBox(height: 12),
            IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: OutlinedButton(
                key: ValueKey('deliver-job-${widget.job['id']}'),
                onPressed: _busy ? null : () => _act(pickup ? 'collected' : 'delivered'),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.check_circle_outline, color: colors.delivered),
                  Text(pickup ? 'Recogido' : many ? 'Entregados' : 'Entregado', textAlign: TextAlign.center),
                ]),
              )),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton(
                key: ValueKey('fail-job-${widget.job['id']}'),
                onPressed: _busy ? null : () => _act(pickup ? 'not_collected' : 'absent'),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.highlight_off, color: colors.pending),
                  Text(pickup ? 'No recogido' : many ? 'No entregados' : 'No entregado', textAlign: TextAlign.center),
                ]),
              )),
            ])),
            // RB-RUTA-041 (Danny, 03/12/2026): only what was noted while
            // reading, large and in one line under the title, without opening.
            Builder(builder: (context) {
              final tags = {for (final job in all) for (final tag in observationTagsOf(job)) parcelObservationTags[tag]!.label};
              final texts = [for (final job in all)
                if (job['observationsEnabled'] == true && '${job['observations'] ?? ''}'.trim().isNotEmpty)
                  '${job['observations']}'.trim()];
              final window = stopWindowOf(all);
              final summary = [...tags, ?window?.label, ...texts].join(' · ');
              return ExpansionTile(title: const Text('Observaciones'),
                key: ValueKey('parcel-observations-${widget.job['id']}'),
                subtitle: summary.isEmpty ? null : Text(summary,
                    key: ValueKey('parcel-observations-summary-${widget.job['id']}'),
                    style: TextStyle(color: colors.finance, fontSize: 17, height: 1.2,
                        fontWeight: FontWeight.w700)),
                tilePadding: EdgeInsets.zero,
                children: [widget.observations],
              );
            }),
          ]),
        ),
      ),
    );
  }
}

/// RB-RUTA-040 P3: pending deliveries of the same portal and the same floor
/// and door, two or more, in the order they are shown (Danny, 2/12/2026: the
/// rider delivers door by door). Pickups, packages already sent to «Intentar
/// más tarde» and packages whose floor is in doubt («10» or «1D») are
/// resolved one by one.
List<List<Map<String, dynamic>>> deliverableStopGroups(List<Map<String, dynamic>> visible) {
  final groups = <String, List<Map<String, dynamic>>>{};
  for (final job in visible) {
    if (job['kind'] == 'pickup' || job['status'] != 'pending') continue;
    final stop = job['stop'];
    if (stop is! String) continue;
    final floor = addressPattern('${job['address'] ?? ''}').floor;
    if (doubtfulFloor(floor) != null) continue;
    groups.putIfAbsent('$stop|${_floorKey(floor)}', () => []).add(job);
  }
  return [for (final g in groups.values) if (g.length > 1) g];
}

String _floorKey(String floor) =>
    floor.trim().toUpperCase().replaceAll(RegExp(r'[ºª°.\s-]'), '');

/// «Entregar los 8 al 1D»; without floor «Entregar los 8 · Portal 7», and
/// the stop ID only when the label has neither.
String deliverStopLabel(List<Map<String, dynamic>> group) {
  final p = addressPattern('${group.first['address'] ?? ''}');
  final floor = p.floor.trim().toUpperCase();
  if (floor.isNotEmpty) return 'Entregar los ${group.length} al $floor';
  if (p.portal.trim().isNotEmpty) return 'Entregar los ${group.length} · Portal ${p.portal.trim()}';
  final codes = stopCodesFor(group);
  return 'Entregar los ${group.length}${codes.isEmpty ? '' : ' · ${codes.join(' · ')}'}';
}

/// RB-RUTA-040 P4: summary and decision of the close of the day in one
/// window. Returns 'close' or 'review'; null keeps the day open.
class WorkdayClosureDialog extends StatelessWidget {
  const WorkdayClosureDialog({required this.jobs, required this.pending, super.key});
  final List<Map<String, dynamic>> jobs;
  final List<Map<String, dynamic>> pending;

  static String operatorsOf(List<Map<String, dynamic>> jobs) {
    final count = <String, int>{};
    for (final job in jobs) {
      final name = shownOperator('${job['visibleBrand'] ?? job['carrierName'] ?? 'Operador sin identificar'}');
      count.update(name, (n) => n + 1, ifAbsent: () => 1);
    }
    return count.entries.map((e) => '${e.value} ${e.key}').join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final delivered = jobs.where((j) => ['delivered', 'delivered_point'].contains(j['status'])).length;
    final collected = jobs.where((j) => j['status'] == 'collected').length;
    final n = pending.length;
    return RiderBizGradientAlertDialog(
      title: const Text('Cerrar jornada', key: Key('closure-summary')),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Entregados: $delivered${collected > 0 ? ' · Recogidos: $collected' : ''}',
            key: const Key('closure-done')),
        if (n > 0) ...[
          const SizedBox(height: 8),
          Text('Sin efectuar: $n (${operatorsOf(pending)})', key: const Key('closure-pending'),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          const Text('Vuelven al operador: cuentan como no efectuados, sin ingresos ni fecha. '
              'El operador reasigna día y repartidor.'),
        ],
        const SizedBox(height: 8),
        const Text('Se guardan el resumen diario y el informe económico.'),
      ]),
      actions: [
        TextButton(key: const Key('closure-back'),
            onPressed: () => Navigator.pop(context), child: const Text('Volver')),
        if (n > 0)
          TextButton(key: const Key('closure-review'),
              onPressed: () => Navigator.pop(context, 'review'),
              child: const Text('Revisar uno a uno')),
        FilledButton(key: const Key('closure-confirm'),
            onPressed: () => Navigator.pop(context, 'close'),
            child: Text(n > 0 ? 'Devolver $n y cerrar' : 'Cerrar jornada')),
      ],
    );
  }
}
