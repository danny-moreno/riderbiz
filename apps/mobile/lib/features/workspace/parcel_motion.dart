import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

Future<void> sendParcelToPending(BuildContext context, {
  required GlobalKey source, required GlobalKey target, required Object id,
}) async {
  if (!context.mounted || MediaQuery.disableAnimationsOf(context)) return;
  final sourceBox = source.currentContext?.findRenderObject();
  final targetBox = target.currentContext?.findRenderObject();
  if (sourceBox is! RenderBox || targetBox is! RenderBox ||
      !sourceBox.hasSize || !targetBox.hasSize) {
    return;
  }
  final overlay = Overlay.of(context, rootOverlay: true);
  final overlayBox = overlay.context.findRenderObject();
  if (overlayBox is! RenderBox) return;
  final start = overlayBox.globalToLocal(sourceBox.localToGlobal(sourceBox.size.center(Offset.zero)));
  final end = overlayBox.globalToLocal(targetBox.localToGlobal(targetBox.size.center(Offset.zero)));
  final done = Completer<void>();
  final theme = Theme.of(context);
  final entry = OverlayEntry(builder: (_) => Positioned.fill(
    child: Theme(data: theme, child: IgnorePointer(child: ExcludeSemantics(child: _ParcelFlight(
      start: start, end: end, id: id,
      onDone: () { if (!done.isCompleted) done.complete(); },
    )))),
  ));
  overlay.insert(entry);
  try {
    await done.future;
  } finally {
    if (entry.mounted) entry.remove();
    entry.dispose();
  }
}

class _ParcelFlight extends StatefulWidget {
  const _ParcelFlight({required this.start, required this.end,
    required this.id, required this.onDone});
  final Offset start, end;
  final Object id;
  final VoidCallback onDone;
  @override
  State<_ParcelFlight> createState() => _ParcelFlightState();
}

class _ParcelFlightState extends State<_ParcelFlight> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this,
      duration: const Duration(milliseconds: 400));

  @override
  void initState() {
    super.initState();
    _controller.forward().orCancel.then((_) => widget.onDone(),
        onError: (Object _) => widget.onDone());
  }

  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) {
      final t = Curves.easeInOutCubic.transform(_controller.value);
      final point = Offset.lerp(widget.start, widget.end, t)! -
          Offset(0, math.sin(math.pi * t) * 40);
      return Stack(children: [Positioned(
        left: point.dx - 60, top: point.dy - 22,
        child: Transform.scale(scale: 1 - .75 * t,
          child: Opacity(opacity: 1 - .5 * t, child: child)),
      )]);
    },
    child: Material(
      key: const Key('parcel-to-pending-flight'),
      color: Theme.of(context).colorScheme.surface,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).colorScheme.primary)),
      child: SizedBox(width: 120, height: 44,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.inventory_2_outlined, size: 20),
          const SizedBox(width: 6),
          Flexible(child: Text('#${widget.id}', maxLines: 1, overflow: TextOverflow.ellipsis)),
        ]),
      ),
    ),
  );
}
