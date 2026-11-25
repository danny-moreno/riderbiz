import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/riderbiz_palette.dart';

class RiderBizBubbleFrame extends StatefulWidget {
  const RiderBizBubbleFrame({
    required this.navigator,
    required this.child,
    super.key,
  });

  final GlobalKey<NavigatorState> navigator;
  final Widget child;

  @override
  State<RiderBizBubbleFrame> createState() => _RiderBizBubbleFrameState();
}

class _RiderBizBubbleFrameState extends State<RiderBizBubbleFrame> {
  static const _channel = MethodChannel('riderbiz/bubble');
  bool _busy = false;
  final _docks = <Object>{};

  void _setDock(Object token, bool active) {
    if (!mounted) return;
    final changed = active ? _docks.add(token) : _docks.remove(token);
    if (changed) setState(() {});
  }

  Future<void> _minimize() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await _channel.invokeMethod<String>('minimize');
      if (!mounted || result == 'minimized') return;
      final page = widget.navigator.currentState?.overlay?.context;
      if (page == null || !page.mounted) return;
      if (result == 'permission_required') {
        final settings = await showDialog<bool>(
          context: page,
          builder: (context) => AlertDialog(
            title: const Text('Burbuja de RiderBiz'),
            content: const Text(
              'Para mostrar el icono flotante, permite que RiderBiz aparezca '
              'sobre otras aplicaciones. Después vuelve y toca Minimizar.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Abrir ajustes'),
              ),
            ],
          ),
        );
        if (mounted && settings == true) {
          await _channel.invokeMethod<void>('openPermissionSettings');
        }
      } else {
        _showUnavailable();
      }
    } on PlatformException {
      _showUnavailable();
    } on MissingPluginException {
      _showUnavailable();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showUnavailable() {
    if (!mounted) return;
    final page = widget.navigator.currentState?.overlay?.context;
    if (page == null || !page.mounted) return;
    ScaffoldMessenger.maybeOf(page)?.showSnackBar(
      const SnackBar(content: Text('No se pudo abrir la burbuja de RiderBiz.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return widget.child;
    }
    final docked = _docks.isNotEmpty;
    return _BubbleControls(
      busy: _busy,
      onMinimize: _minimize,
      setDock: _setDock,
      docks: Set.unmodifiable(_docks),
      child: Column(
        children: [
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: !docked,
              child: widget.child,
            ),
          ),
          if (!docked)
            Material(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: SafeArea(
                top: false,
                child: Center(
                  child: RiderBizMinimizeButton(
                    busy: _busy,
                    onPressed: _minimize,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BubbleControls extends InheritedWidget {
  const _BubbleControls({
    required this.busy,
    required this.onMinimize,
    required this.setDock,
    required this.docks,
    required super.child,
  });
  final bool busy;
  final VoidCallback onMinimize;
  final void Function(Object, bool) setDock;
  final Set<Object> docks;

  static _BubbleControls? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_BubbleControls>();

  @override
  bool updateShouldNotify(_BubbleControls oldWidget) =>
      busy != oldWidget.busy || !setEquals(docks, oldWidget.docks);
}

/// Dock the existing Android action above the persistent navigation row.
/// Screens without that row retain the standalone action in the outer frame.
class RiderBizBubbleDock extends StatefulWidget {
  const RiderBizBubbleDock({required this.child, super.key});
  final Widget child;

  /// The outer frame already reserves the complete minimize touch area.
  static bool hasMinimizeOf(BuildContext context) =>
      _BubbleControls.maybeOf(context) != null;

  static double overlapOf(BuildContext context) => 0;

  @override
  State<RiderBizBubbleDock> createState() => _RiderBizBubbleDockState();
}

/// With Scaffold.extendBody, paint the screen behind the transparent cap row,
/// but stop its navigator at the opaque navigation surface. Content SafeAreas
/// reserve the cap's touch area while backgrounds (such as the map) continue.
class RiderBizBubbleBackdrop extends StatelessWidget {
  const RiderBizBubbleBackdrop({required this.enabled, required this.child, super.key});
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final overlap = enabled ? RiderBizBubbleDock.overlapOf(context) : 0.0;
    if (overlap == 0) return child;
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: math.max(0.0, media.padding.bottom - overlap)),
      child: MediaQuery(
        data: media.copyWith(
          padding: media.padding.copyWith(bottom: overlap),
          viewPadding: media.viewPadding.copyWith(bottom: overlap),
        ),
        child: child,
      ),
    );
  }
}

class _RiderBizBubbleDockState extends State<RiderBizBubbleDock> {
  final _token = Object();
  void Function(Object, bool)? _register;
  bool _active = false;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controls = _BubbleControls.maybeOf(context);
    final register = controls?.setDock;
    // Popups make a page non-current without hiding its navigation. Overlay
    // disables tickers only when an opaque page covers this subtree, so keep
    // the same dock under dialogs, sheets and menus instead of moving it.
    final active = controls != null && TickerMode.valuesOf(context).enabled;
    if (register == _register && active == _active) return;
    final previous = _register;
    _register = register;
    _active = active;
    final generation = ++_generation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _generation) return;
      if (previous != register) previous?.call(_token, false);
      register?.call(_token, active);
    });
  }

  @override
  void dispose() {
    _generation++;
    final register = _register;
    WidgetsBinding.instance.addPostFrameCallback((_) => register?.call(_token, false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Icon only; the navigation row owns the system inset and the touch area.
class RiderBizMinimizeButton extends StatelessWidget {
  const RiderBizMinimizeButton({this.onPressed, this.busy = false, this.docked = false, super.key});
  final bool docked;
  final VoidCallback? onPressed;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    final controls = _BubbleControls.maybeOf(context);
    final diameter = docked ? 60.0 : 48.0;
    final button = SizedBox.square(
      dimension: diameter,
      child: IconButton.filled(
        key: const Key('riderbiz-minimize-bubble'),
        iconSize: docked ? 38 : 28,
        onPressed: busy || controls?.busy == true ? null : onPressed ?? controls?.onMinimize,
        style: IconButton.styleFrom(
          backgroundColor: RiderBizPalette.volt,
          disabledBackgroundColor: RiderBizPalette.volt,
          foregroundColor: RiderBizPalette.navyInk,
          disabledForegroundColor: RiderBizPalette.navyInk,
          shape: const CircleBorder(),
          padding: EdgeInsets.zero,
          minimumSize: const Size(48, 48)),
        icon: CustomPaint(size: Size.square(docked ? 38 : 28), painter: const _MinimizeGlyph()),
      ),
    );
    // The outer frame is built above Navigator. Its temporary/standalone
    // button has no Overlay ancestor; the docked navigation button has one.
    return Semantics(label: 'Minimizar RiderBiz en burbuja', button: true,
      child: Overlay.maybeOf(context) == null
        ? button
        : Tooltip(message: 'Minimizar', child: button),
    );
  }
}

class _MinimizeGlyph extends CustomPainter {
  const _MinimizeGlyph();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final pen = Paint()
      ..color = RiderBizPalette.navyInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final window = Path()
      ..moveTo(14.5, 21)..lineTo(4.5, 21)..quadraticBezierTo(2, 21, 2, 18.5)
      ..lineTo(2, 4.5)..quadraticBezierTo(2, 2, 4.5, 2)
      ..lineTo(18.5, 2)..quadraticBezierTo(21, 2, 21, 4.5)..lineTo(21, 14);
    canvas.drawPath(window, pen);
    canvas.drawPath(Path()..moveTo(8.5, 8.5)..lineTo(15, 15)
      ..moveTo(10.5, 15)..lineTo(15, 15)..lineTo(15, 10.5), pen);
    canvas.drawCircle(const Offset(20.5, 20), 3.2, Paint()..color = RiderBizPalette.navyInk);
  }

  @override
  bool shouldRepaint(_MinimizeGlyph oldDelegate) => false;
}

class RiderBizSemicircleMinimizeButton extends StatelessWidget {
  const RiderBizSemicircleMinimizeButton({required this.onPressed,
    this.busy = false, super.key});
  final VoidCallback onPressed;
  final bool busy;
  static double touchHeightFor(BuildContext context) => 48;
  @override
  Widget build(BuildContext context) => RiderBizMinimizeButton(
    onPressed: onPressed, busy: busy);
}
