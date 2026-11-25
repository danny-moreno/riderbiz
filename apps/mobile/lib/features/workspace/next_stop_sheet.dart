import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'workspace_components.dart';
import '../../theme/riderbiz_palette.dart';
import '../../theme/riderbiz_gradients.dart';

class NextStopSummary extends StatelessWidget {
  const NextStopSummary({
    required this.jobs,
    required this.onDetails,
    super.key,
  });
  final List<Map<String, dynamic>> jobs;
  final VoidCallback onDetails;

  static List<String> zonesFor(List<Map<String, dynamic>> jobs) => jobs
      .map((j) => (j['zone'] as String?)?.trim() ?? '')
      .where((zone) => zone.isNotEmpty)
      .toSet()
      .toList();
  static String kindFor(List<Map<String, dynamic>> jobs) {
    final delivery = jobs.any((j) => j['kind'] == 'delivery');
    final pickup = jobs.any((j) => j['kind'] == 'pickup');
    return delivery && pickup
        ? 'Entrega y recogida'
        : pickup
        ? 'Recogida'
        : 'Entrega';
  }

  static String countFor(int count) =>
      '$count ${count == 1 ? 'paquete' : 'paquetes'}';
  static String addressFor(List<Map<String, dynamic>> jobs) =>
      jobs.firstOrNull?['address'] as String? ?? 'Dirección no disponible';
  /// The map only knew the street, not the portal: shown on the same line.
  static String operationFor(List<Map<String, dynamic>> jobs) =>
      '${kindFor(jobs)} · ${countFor(jobs.length)}'
      '${jobs.any((j) => j['positionApproximate'] == true) ? ' · posición aproximada' : ''}';
  static const titleStyle = TextStyle(
    fontFamily: 'Poppins', fontSize: 12, height: 1.2,
  );
  static const addressStyle = TextStyle(
    fontFamily: 'Poppins', fontSize: 15, height: 1.2,
    fontWeight: FontWeight.w600,
  );
  static const kindStyle = TextStyle(
    fontFamily: 'Poppins', fontSize: 13, height: 1.25,
  );
  static const captionStyle = TextStyle(
    fontFamily: 'Poppins', fontSize: 12, height: 1.2,
  );
  static TextStyle codeStyle(List<String> zones) => TextStyle(
    fontFamily: 'Poppins',
    fontSize: zones.isEmpty ? 16 : zones.length == 1 ? 30 : 23,
    height: 1.05,
    fontWeight: FontWeight.w700,
  );

  /// The collapsed sheet reserves the actual text height, including enlarged
  /// text, long addresses, and more than one zone at the same stop.
  static double heightFor(
    BuildContext context,
    double width,
    List<Map<String, dynamic>> jobs,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    final left = (width - 12) * .7, right = (width - 12) * .3 - 16;
    double height(String text, TextStyle style, double maxWidth) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        locale: Localizations.maybeLocaleOf(context),
      )..layout(maxWidth: math.max(1, maxWidth));
      final result = painter.height;
      painter.dispose();
      return result;
    }
    final leftHeight = height('Siguiente paquete', titleStyle, left) + 4 +
        height(addressFor(jobs), addressStyle, left) + 4 +
        height(operationFor(jobs), kindStyle, left);
    final zones = zonesFor(jobs);
    final labels = zones.isEmpty ? ['Sin asignar'] : zones;
    final rightHeight = 16 +
        height(zones.length > 1 ? 'Zonas' : 'Zona', captionStyle, right - 18) + 4 +
        labels.fold<double>(0, (sum, zone) =>
            sum + height(zone, codeStyle(zones), right)) +
        (labels.length - 1) * 4;
    return math.max(leftHeight, rightHeight);
  }

  @override
  Widget build(BuildContext context) {
    final zones = zonesFor(jobs);
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Información de los paquetes',
      child: InkWell(
        key: const Key('next-stop-open-packages'),
        onTap: onDetails,
        borderRadius: BorderRadius.circular(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 7,
              child: Column(
                key: const Key('next-stop-information'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Siguiente paquete', style: titleStyle),
                  const SizedBox(height: 4),
                  Text(addressFor(jobs), style: addressStyle),
                  const SizedBox(height: 4),
                  Text(
                    operationFor(jobs),
                    key: const Key('next-stop-package-count'),
                    style: kindStyle,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: Container(
                key: const Key('next-stop-zone-information'),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            zones.length > 1 ? 'Zonas' : 'Zona',
                            style: captionStyle,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Tooltip(
                          message: 'Información de los paquetes',
                          child: Icon(Icons.info_outline, size: 16),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    for (var i = 0; i < (zones.isEmpty ? 1 : zones.length); i++) ...[
                      if (i > 0) const SizedBox(height: 4),
                      Text(
                        zones.isEmpty ? 'Sin asignar' : zones[i],
                        key: ValueKey('next-stop-zone-$i'),
                        textAlign: TextAlign.center,
                        style: codeStyle(zones).copyWith(color: colors.onSurface),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NextStopSheet extends StatefulWidget {
  const NextStopSheet({
    required this.jobs,
    required this.onDetails,
    required this.children,
    this.locationMode = false,
    super.key,
  });
  final List<Map<String, dynamic>> jobs;
  final VoidCallback onDetails;
  final List<Widget> children;
  final bool locationMode;

  static double minimumHeightFor(BuildContext context, double width,
      List<Map<String, dynamic>> jobs) {
    final summary = jobs.isEmpty
        ? 60.0
        : NextStopSummary.heightFor(context, width - 32, jobs);
    return 24 + summary + 16 +
        MediaQuery.viewPaddingOf(context).bottom;
  }

  @override
  State<NextStopSheet> createState() => _NextStopSheetState();
}

class _NextStopSheetState extends State<NextStopSheet> {
  final _controller = DraggableScrollableController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle(double minimum, double maximum) {
    if (!_controller.isAttached) return;
    final target = _controller.size > minimum + .02 ? minimum : maximum;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpTo(target);
    } else {
      _controller.animateTo(target,
          duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final topSafe = MediaQuery.viewPaddingOf(context).top;
      final wanted = NextStopSheet.minimumHeightFor(
          context, box.maxWidth, widget.jobs);
      // Keep the compact header/progress visible even with the list expanded.
      final maximumHeight = math.max(1.0, box.maxHeight - topSafe - 100);
      final minimumHeight = math.min(wanted, maximumHeight);
      final minimum = (minimumHeight / box.maxHeight).clamp(.1, .95);
      final maximum = math.max(minimum,
          (maximumHeight / box.maxHeight).clamp(.1, .95));
      return DraggableScrollableSheet(
        key: const Key('next-stop-sheet'),
        controller: _controller,
        initialChildSize: minimum,
        minChildSize: minimum,
        maxChildSize: maximum,
        shouldCloseOnMinExtent: false,
        snap: true,
        builder: (context, scroll) => ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: DecoratedBox(
            key: const Key('next-stop-sheet-surface'),
            decoration: BoxDecoration(
              gradient: RiderBizGradients.panel(
                RiderBizPalette.of(context), opacity: .7,
              ),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ListView(
                    key: const Key('next-stop-pending-list'),
                    controller: scroll,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                        Semantics(
                          button: true,
                          label: 'Desplegar o recoger los servicios pendientes',
                          child: InkWell(
                            onTap: () => _toggle(minimum, maximum),
                            child: SizedBox(
                              key: const Key('next-stop-drag-handle'),
                              height: 24,
                              child: Center(
                                child: Container(
                                  width: 42, height: 5,
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.onSurface
                                        .withValues(alpha: .4),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (widget.jobs.isNotEmpty)
                          NextStopSummary(jobs: widget.jobs,
                              onDetails: widget.onDetails)
                        else
                          InkWell(
                            key: const Key('next-stop-open-packages'),
                            onTap: widget.onDetails,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(widget.locationMode ? 'Paquetes pendientes' : 'Recorrido revisado',
                                    style: NextStopSummary.addressStyle),
                                Text(widget.locationMode ? 'Despliega para consultar las demás ubicaciones.' : 'Revisa los pendientes antes del cierre.'),
                              ],
                            ),
                          ),
                        const SizedBox(height: 16),
                        workHeading('Entregas y recogidas pendientes'),
                        ...widget.children,
                        const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// The close control stays reachable while parcel details scroll independently.
/// Presented by a modal bottom sheet with its standard draggable handle.
class ParcelDetailsSheet extends StatelessWidget {
  const ParcelDetailsSheet({
    required this.children,
    required this.onClose,
    this.footer,
    super.key,
  });
  final List<Widget> children;
  final VoidCallback onClose;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: LayoutBuilder(
    builder: (context, box) => SizedBox(
      height: box.maxHeight * .82,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              key: const Key('parcel-details-list'),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: spaceWorkChildren(children),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (footer case final action?) ...[
                    action,
                    const SizedBox(height: 16),
                  ],
                  OutlinedButton.icon(
                key: const Key('parcel-details-close'),
                onPressed: onClose,
                icon: const Icon(Icons.close),
                label: const Text('Cerrar'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
    ),
  );
}
