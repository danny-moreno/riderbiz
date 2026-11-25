import 'package:flutter/material.dart';

import '../../theme/riderbiz_gradients.dart';

import 'riderbiz_motion.dart';

/// A display-only zone notice. It never derives a zone from an operator code.
class AnimatedZoneBadge extends StatefulWidget {
  const AnimatedZoneBadge({
    super.key,
    this.readingReference,
    this.zoneIdentifier,
    this.isSynthetic = false,
    this.persistent = false,
    this.zoneColor,
  });

  final String? readingReference;
  final String? zoneIdentifier;
  final bool isSynthetic;
  /// Stays visible until the next confirmed reading (Danny, 23/11/2026).
  final bool persistent;
  /// The colour given to the zone in its configuration (load zones).
  final Color? zoneColor;

  @override
  State<AnimatedZoneBadge> createState() => _AnimatedZoneBadgeState();
}

class _AnimatedZoneBadgeState extends State<AnimatedZoneBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;
  late final Animation<Offset> _slide;
  String? _lastToken;
  String? _zone;
  bool _synthetic = false;
  bool _hasEvent = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
      animationBehavior: AnimationBehavior.preserve,
    );
    _controller.addStatusListener((status) {
      // animateTo() also reports «completed» when the persistent badge stops
      // at its resting point; only the real end of the cycle hides it.
      if (status == AnimationStatus.completed &&
          _controller.value >= _controller.upperBound) {
        _zone = null;
        _hasEvent = false;
      }
    });
    _opacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 4),
      TweenSequenceItem(tween: ConstantTween<double>(1), weight: 92),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 4),
    ]).animate(_controller);
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.88,
          end: 1.012,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 2.8,
      ),
      TweenSequenceItem(tween: Tween(begin: 1.012, end: 1.0), weight: 1.2),
      TweenSequenceItem(tween: ConstantTween<double>(1), weight: 92),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.96), weight: 4),
    ]).animate(_controller);
    _slide = TweenSequence<Offset>([
      TweenSequenceItem(
        tween: Tween(
          begin: const Offset(0.08, -0.04),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 4,
      ),
      TweenSequenceItem(tween: ConstantTween<Offset>(Offset.zero), weight: 92),
      TweenSequenceItem(
        tween: Tween(begin: Offset.zero, end: const Offset(0.03, -0.03)),
        weight: 4,
      ),
    ]).animate(_controller);
    _updateReading();
  }

  @override
  void didUpdateWidget(covariant AnimatedZoneBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateReading();
  }

  void _updateReading() {
    final reference = widget.readingReference;
    if (reference == null) {
      return;
    }
    final zone = widget.zoneIdentifier?.trim();
    final token = '$reference:${zone ?? ''}:${widget.isSynthetic}';
    if (token == _lastToken) {
      return;
    }
    _lastToken = token;
    _zone = zone == null || zone.isEmpty ? null : zone;
    _synthetic = _zone != null && widget.isSynthetic;
    _hasEvent = true;
    if (widget.persistent) {
      // Entrance only; then it stays until the next reading replaces it.
      _controller.value = 0;
      _controller.animateTo(.05, duration: const Duration(milliseconds: 260));
    } else {
      _controller.forward(from: 0);
    }
  }

  /// Readable text on the zone colour (dark ink on light colours).
  Color get _ink {
    final c = widget.zoneColor;
    if (_zone == null || c == null) return RiderBizMotion.cloud;
    return c.computeLuminance() > .45 ? const Color(0xFF102D33) : RiderBizMotion.cloud;
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (!_hasEvent || _controller.value >= _controller.upperBound) {
            return const SizedBox.shrink();
          }
          final card = Semantics(
            liveRegion: true,
            excludeSemantics: true,
            label: _zone == null
                ? 'Zona sin asignar'
                : _synthetic
                ? 'Zona de prueba $_zone'
                : 'Zona $_zone',
            child: DecoratedBox(
              key: const ValueKey('label-zone-badge-surface'),
              decoration: BoxDecoration(
                gradient: RiderBizGradients.colored(
                  _zone == null
                      ? const Color(0xF2684804)
                      : widget.zoneColor ?? RiderBizMotion.midnight,
                  foreground: _ink,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _zone == null
                      ? RiderBizMotion.cloud
                      : widget.zoneColor == null ? RiderBizMotion.aqua : _ink.withValues(alpha: .55),
                  width: 2,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'ZONA',
                        style: TextStyle(
                          color: _ink,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: Text(
                            _zone ?? 'SIN\nASIGNAR',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _ink,
                              fontSize: _zone == null ? 22 : 56,
                              letterSpacing: 0.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_synthetic)
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'PRUEBA',
                          style: TextStyle(
                            color: RiderBizMotion.cloud,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
          if (MediaQuery.disableAnimationsOf(context)) {
            return card;
          }
          return FadeTransition(
            opacity: _opacity,
            child: SlideTransition(
              position: _slide,
              child: ScaleTransition(scale: _scale, child: card),
            ),
          );
        },
      ),
    ),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
