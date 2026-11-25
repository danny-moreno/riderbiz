import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/riderbiz_brand_motion.dart';

typedef StartupDashboardBuilder = Widget Function(
  BuildContext context,
  VoidCallback onReady,
  VoidCallback onFailure,
);

/// Shows the loading surface until both the first data load and its visible
/// minimum have completed. The Dashboard keeps its existing data and layout.
class RiderBizStartupGate extends StatefulWidget {
  const RiderBizStartupGate({
    required this.dashboardBuilder,
    this.minimumDisplay = const Duration(milliseconds: 2400),
    this.loadTimeout = const Duration(seconds: 20),
    this.onRevealed,
    super.key,
  });

  final StartupDashboardBuilder dashboardBuilder;
  final Duration minimumDisplay;
  final Duration loadTimeout;
  final VoidCallback? onRevealed;

  @override
  State<RiderBizStartupGate> createState() => _RiderBizStartupGateState();
}

class _RiderBizStartupGateState extends State<RiderBizStartupGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  Timer? _minimumTimer;
  Timer? _timeoutTimer;
  int _attempt = 0;
  bool _ready = false;
  bool _minimumElapsed = false;
  bool _visible = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1650),
    );
    _startAfterPaint();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateMotion();
  }

  void _updateMotion() {
    if (MediaQuery.disableAnimationsOf(context) || _visible || _failed) {
      _motion.stop();
      _motion.value = 1;
    } else if (!_motion.isCompleted && !_motion.isAnimating) {
      _motion.forward();
    }
  }

  void _startAfterPaint() {
    final attempt = _attempt;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || attempt != _attempt || _failed) return;
      _minimumTimer = Timer(widget.minimumDisplay, () {
        if (!mounted || attempt != _attempt || _failed) return;
        _minimumElapsed = true;
        _revealIfReady();
      });
      _timeoutTimer = Timer(widget.loadTimeout, () => _fail(attempt));
    });
  }

  void _loaded(int attempt) {
    if (!mounted || attempt != _attempt || _failed || _visible) return;
    _ready = true;
    _revealIfReady();
  }

  void _revealIfReady() {
    if (!_ready || !_minimumElapsed || _failed || _visible) return;
    _timeoutTimer?.cancel();
    _motion.stop();
    setState(() => _visible = true);
    final attempt = _attempt;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _visible && attempt == _attempt) widget.onRevealed?.call();
    });
  }

  void _fail(int attempt) {
    if (!mounted || attempt != _attempt || _visible || _failed) return;
    _minimumTimer?.cancel();
    _timeoutTimer?.cancel();
    _motion.stop();
    setState(() => _failed = true);
  }

  void _retry() {
    _minimumTimer?.cancel();
    _timeoutTimer?.cancel();
    setState(() {
      _attempt++;
      _ready = false;
      _minimumElapsed = false;
      _failed = false;
    });
    _motion.reset();
    _updateMotion();
    _startAfterPaint();
  }

  @override
  void dispose() {
    _minimumTimer?.cancel();
    _timeoutTimer?.cancel();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final attempt = _attempt;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!_failed)
          Offstage(
            offstage: !_visible,
            child: KeyedSubtree(
              key: ValueKey(attempt),
              child: widget.dashboardBuilder(
                context,
                () => _loaded(attempt),
                () => _fail(attempt),
              ),
            ),
          ),
        if (!_visible)
          Scaffold(
            key: const Key('riderbiz-startup-loading'),
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(28),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_failed)
                          Icon(
                            Icons.cloud_off_outlined,
                            size: 64,
                            color: Theme.of(context).colorScheme.primary,
                          )
                        else
                          RiderBizBrandMotion(progress: _motion),
                        const SizedBox(height: 24),
                        Text(
                          _failed
                              ? 'Tu inicio necesita otro intento'
                              : 'Tu trabajo. Todo su potencial.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontSize: 15.6),
                        ),
                        const SizedBox(height: 12),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _failed
                                ? 'No se pudo cargar el Dashboard. Tus datos se conservan.'
                                : 'Preparando tu jornada…',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        const SizedBox(height: 24),
                        if (_failed)
                          FilledButton.icon(
                            key: const Key('riderbiz-startup-retry'),
                            onPressed: _retry,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Reintentar'),
                          )
                        else if (MediaQuery.disableAnimationsOf(context))
                          const Icon(
                            Icons.hourglass_top_outlined,
                            semanticLabel: 'Cargando',
                          )
                        else
                          const CircularProgressIndicator(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
