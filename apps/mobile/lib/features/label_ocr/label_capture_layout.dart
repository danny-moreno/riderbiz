import 'package:flutter/material.dart';

import '../../theme/riderbiz_action_spacing.dart';
import 'package:flutter/services.dart';

import 'animated_zone_badge.dart';
import '../../theme/riderbiz_gradients.dart';
import '../../theme/riderbiz_palette.dart';
import 'label_capture_timing.dart';
import 'riderbiz_motion.dart';
import 'ocr_light_control.dart';
import 'ocr_light_policy.dart';

/// Fills the viewport without stretching the camera image.
/// Excess image margins are cropped for display only.
class CoverCameraPreview extends StatelessWidget {
  const CoverCameraPreview({
    super.key,
    required this.aspectRatio,
    required this.child,
  });

  final double aspectRatio;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (!aspectRatio.isFinite || aspectRatio <= 0) {
        return const ColoredBox(color: Colors.black);
      }
      var width = constraints.maxWidth;
      var height = width / aspectRatio;
      if (height < constraints.maxHeight) {
        height = constraints.maxHeight;
        width = height * aspectRatio;
      }
      return ClipRect(
        child: OverflowBox(
          alignment: Alignment.center,
          minWidth: width,
          maxWidth: width,
          minHeight: height,
          maxHeight: height,
          child: SizedBox(width: width, height: height, child: child),
        ),
      );
    },
  );
}

class LabelCaptureLayout extends StatelessWidget {
  const LabelCaptureLayout({
    super.key,
    required this.preview,
    required this.count,
    required this.onFinish,
    this.reference,
    this.repeated = false,
    this.operatorName,
    this.zoneIdentifier,
    this.zoneIsSynthetic = false,
    this.notice,
    this.cameraError,
    this.onRetryCamera,
    this.lightMode = OcrLightMode.auto,
    this.lightOn = false,
    this.lightAvailable = true,
    this.onLightModeChanged,
  });

  final Widget preview;
  final int count;
  final VoidCallback onFinish;
  final String? reference;
  final bool repeated;
  final String? operatorName;
  final String? zoneIdentifier;
  final bool zoneIsSynthetic;
  final String? notice;
  final String? cameraError;
  final VoidCallback? onRetryCamera;
  final OcrLightMode lightMode;
  final bool lightOn;
  final bool lightAvailable;
  final ValueChanged<OcrLightMode>? onLightModeChanged;

  Widget _buildCountHeader(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const label = Text(
        'LECTURA AUTOMÁTICA',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: RiderBizMotion.cloud,
          fontWeight: FontWeight.bold,
        ),
      );
      final counter = Semantics(
        label: 'Etiquetas leídas: $count',
        excludeSemantics: true,
        child: RiderBizAnimatedCount(value: count),
      );
      final stack =
          MediaQuery.textScalerOf(context).scale(14) > 20 ||
          constraints.maxWidth < 140;
      return stack
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [label, const SizedBox(height: 4), counter],
            )
          : Row(
              children: [
                const Expanded(child: label),
                const SizedBox(width: 12),
                counter,
              ],
            );
    },
  );

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          key: const ValueKey('label-camera-viewport'),
          color: Colors.black,
          child: SizedBox.expand(child: preview),
        ),
        SafeArea(
          bottom: RiderBizActionSpacing.safeAreaBottom(context),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, RiderBizActionSpacing.bottom(context, fallback: 16)),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: RiderBizMotion.midnight,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: _buildCountHeader(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox.square(
                      key: const ValueKey('label-zone-badge-slot'),
                      dimension:
                          (MediaQuery.sizeOf(context).shortestSide * 0.28)
                              .clamp(84.0, 128.0)
                              .toDouble(),
                      child: AnimatedZoneBadge(
                        readingReference: cameraError == null
                            ? reference
                            : null,
                        zoneIdentifier: zoneIdentifier,
                        isSynthetic: zoneIsSynthetic,
                      ),
                    ),
                  ],
                ),
                if (onLightModeChanged != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OcrLightControl(
                      mode: lightMode,
                      isOn: lightOn,
                      available: lightAvailable,
                      onChanged: onLightModeChanged!,
                    ),
                  ),
                if (cameraError != null && onRetryCamera != null)
                  TextButton(
                    onPressed: onRetryCamera,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: RiderBizMotion.midnight,
                    ),
                    child: const Text('Reintentar cámara'),
                  ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => Align(
                      alignment: Alignment.bottomCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 560,
                          maxHeight: constraints.maxHeight,
                        ),
                        child: ClipRect(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedReadingFeedback(
                                  reference: cameraError == null
                                      ? reference
                                      : null,
                                  operatorName: operatorName,
                                  repeated: repeated,
                                  error: cameraError,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const ValueKey('label-finish-reading'),
                    onPressed: onFinish,
                    style: FilledButton.styleFrom(
                      backgroundColor: RiderBizMotion.cloud,
                      foregroundColor: RiderBizMotion.midnight,
                      minimumSize: const Size(0, 52),
                    ),
                    child: const Text('FINALIZAR LECTURA'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// A functional Material-inspired reveal. The 2 s notice is presentation only:
/// new references interrupt immediately, and the camera never waits for it.
class AnimatedReadingFeedback extends StatefulWidget {
  const AnimatedReadingFeedback({
    super.key,
    this.reference,
    this.operatorName,
    this.error,
    this.repeated = false,
    this.successTitle = 'LEÍDO',
    this.successSubtitle,
  });
  final String? reference;
  final String? operatorName;
  final String? error;
  final bool repeated;
  final String successTitle;
  final String? successSubtitle;

  @override
  State<AnimatedReadingFeedback> createState() =>
      _AnimatedReadingFeedbackState();
}

class _AnimatedReadingFeedbackState extends State<AnimatedReadingFeedback>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;
  late final Animation<Offset> _position;
  String? _lastToken;
  String? _reference;
  String? _operator;
  String? _error;
  bool _repeated = false;
  String _title = 'LEÍDO';
  String? _subtitle;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: LabelCaptureTiming.confirmation,
      animationBehavior: AnimationBehavior.preserve,
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _reference = null;
        _operator = null;
        _error = null;
      }
    });
    _opacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.0,
          end: 1.0,
        ).chain(CurveTween(curve: RiderBizMotion.settle)),
        weight: 9,
      ),
      TweenSequenceItem(tween: ConstantTween<double>(1), weight: 82),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeInCubic)),
        weight: 9,
      ),
    ]).animate(_controller);
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.965,
          end: 1.0,
        ).chain(CurveTween(curve: RiderBizMotion.settle)),
        weight: 9,
      ),
      TweenSequenceItem(tween: ConstantTween<double>(1), weight: 82),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.985), weight: 9),
    ]).animate(_controller);
    _position = TweenSequence<Offset>([
      TweenSequenceItem(
        tween: Tween(
          begin: const Offset(0, 0.10),
          end: Offset.zero,
        ).chain(CurveTween(curve: RiderBizMotion.settle)),
        weight: 9,
      ),
      TweenSequenceItem(tween: ConstantTween<Offset>(Offset.zero), weight: 82),
      TweenSequenceItem(
        tween: Tween(
          begin: Offset.zero,
          end: const Offset(0, -0.05),
        ).chain(CurveTween(curve: Curves.easeInCubic)),
        weight: 9,
      ),
    ]).animate(_controller);
    _updateEvent();
  }

  @override
  void didUpdateWidget(covariant AnimatedReadingFeedback oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateEvent();
  }

  void _updateEvent() {
    final token = widget.reference != null
        ? 'read:${widget.reference}:${widget.repeated}'
        : widget.error != null
        ? 'error:${widget.error}'
        : null;
    if (token == null) {
      _lastToken = null;
      return;
    }
    if (token == _lastToken) {
      return;
    }
    _lastToken = token;
    _reference = widget.reference;
    _operator = widget.operatorName;
    _repeated = widget.repeated;
    _title = widget.successTitle;
    _subtitle = widget.successSubtitle;
    _error = widget.reference == null ? widget.error : null;
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if ((_reference == null && _error == null) ||
              _controller.value >= _controller.upperBound) {
            return const SizedBox.shrink();
          }
          final success = _reference != null;
          final positive = success && !_repeated;
          final successColor = RiderBizColors.of(context).delivered;
          final foreground = positive
              ? RiderBizGradients.foregroundOn(successColor)
              : RiderBizMotion.cloud;
          final reducedMotion = MediaQuery.disableAnimationsOf(context);
          final checkProgress = reducedMotion
              ? 1.0
              : const Interval(
                  0.02,
                  0.09,
                  curve: Curves.easeOut,
                ).transform(_controller.value);
          final card = Semantics(
            liveRegion: true,
            child: DecoratedBox(
              key: const ValueKey('label-animated-feedback'),
              decoration: BoxDecoration(
                gradient: RiderBizGradients.colored(
                  positive ? successColor : RiderBizMotion.error,
                  foreground: foreground,
                ),
                borderRadius: BorderRadius.circular(24),
                border: success
                    ? Border.all(
                        color: _repeated
                            ? RiderBizMotion.error
                            : successColor,
                        width: 1,
                      )
                    : null,
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x24000000),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (positive)
                      DecoratedBox(
                        decoration: const BoxDecoration(
                          color: RiderBizMotion.cloud,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.square(
                          dimension: 42,
                          child: CustomPaint(
                            key: const ValueKey('riderbiz-check-draw'),
                            painter: RiderBizCheckPainter(
                              progress: checkProgress,
                            ),
                          ),
                        ),
                      )
                    else
                      SizedBox.square(
                        dimension: 42,
                        child: Icon(
                          success
                              ? Icons.replay_rounded
                              : Icons.error_outline_rounded,
                          color: RiderBizMotion.cloud,
                          size: 30,
                        ),
                      ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            success
                                ? (_repeated ? 'Paquete ya leído' : _title)
                                : 'FALLO DE LECTURA',
                            style: TextStyle(
                              color: foreground,
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            success
                                ? (_repeated
                                      ? 'Esta lectura ya está registrada.'
                                      : _subtitle ??
                                            '$_reference · ${_operator ?? ''}')
                                : _error!,
                            style: TextStyle(color: foreground, fontSize: 15),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          if (reducedMotion) {
            return card;
          }
          return FadeTransition(
            key: const ValueKey('label-feedback-fade'),
            opacity: _opacity,
            child: SlideTransition(
              position: _position,
              child: ScaleTransition(
                key: const ValueKey('riderbiz-feedback-scale'),
                scale: _scale,
                child: card,
              ),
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
