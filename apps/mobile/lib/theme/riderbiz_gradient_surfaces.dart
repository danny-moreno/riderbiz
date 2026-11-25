import 'package:flutter/material.dart';

import 'riderbiz_gradients.dart';
import 'riderbiz_palette.dart';

/// Paint the fill on the Material ink layer, below both content and ripples.
/// Material does not call ShapeBorder.paintInterior for its background.
class RiderBizGradientSurface extends StatelessWidget {
  const RiderBizGradientSurface({
    super.key,
    required this.child,
    this.color,
    this.shape = const RoundedRectangleBorder(),
  });

  final Widget child;
  final Color? color;
  final ShapeBorder shape;

  @override
  Widget build(BuildContext context) {
    final palette = RiderBizPalette.of(context);
    final base = color ?? palette.surface;
    if (base.a == 0) return child;
    final neutral = [
      palette.surface,
      palette.soft,
      palette.fiscal,
      palette.background,
    ].contains(base);
    return Ink(
      decoration: ShapeDecoration(
        gradient: neutral
            ? RiderBizGradients.panel(palette, base: base)
            : RiderBizGradients.colored(
                base,
                foreground: RiderBizGradients.foregroundOn(base),
              ),
        shape: shape,
      ),
      child: child,
    );
  }
}

/// Standard card behavior with a themed fill behind its child.
class RiderBizGradientCard extends StatelessWidget {
  const RiderBizGradientCard({
    super.key,
    this.color,
    this.shadowColor,
    this.surfaceTintColor,
    this.elevation,
    this.shape,
    this.borderOnForeground = true,
    this.margin,
    this.clipBehavior,
    this.child,
    this.semanticContainer = true,
  });

  final Color? color, shadowColor, surfaceTintColor;
  final double? elevation;
  final ShapeBorder? shape;
  final bool borderOnForeground, semanticContainer;
  final EdgeInsetsGeometry? margin;
  final Clip? clipBehavior;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = CardTheme.of(context);
    return Card(
      color: color,
      shadowColor: shadowColor,
      surfaceTintColor: surfaceTintColor,
      elevation: elevation,
      shape: shape,
      borderOnForeground: borderOnForeground,
      margin: margin,
      clipBehavior: clipBehavior,
      semanticContainer: semanticContainer,
      child: RiderBizGradientSurface(
        color: color ?? theme.color,
        shape: shape ?? theme.shape ?? const RoundedRectangleBorder(),
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}

/// Keep AlertDialog's sizing, semantics and actions; decorate its content layer.
class RiderBizGradientAlertDialog extends AlertDialog {
  const RiderBizGradientAlertDialog({
    super.key,
    super.icon,
    super.iconPadding,
    super.iconColor,
    super.title,
    super.titlePadding,
    super.titleTextStyle,
    super.content,
    super.contentPadding,
    super.contentTextStyle,
    super.actions,
    super.actionsPadding,
    super.actionsAlignment,
    super.actionsOverflowAlignment,
    super.actionsOverflowDirection,
    super.actionsOverflowButtonSpacing,
    super.buttonPadding,
    super.backgroundColor,
    super.elevation,
    super.shadowColor,
    super.surfaceTintColor,
    super.semanticLabel,
    super.insetPadding,
    super.clipBehavior,
    super.shape,
    super.alignment,
    super.constraints,
    super.scrollable,
  });

  @override
  Widget build(BuildContext context) {
    final dialog = super.build(context) as Dialog;
    final theme = DialogTheme.of(context);
    return Dialog(
      backgroundColor: dialog.backgroundColor,
      elevation: dialog.elevation,
      shadowColor: dialog.shadowColor,
      surfaceTintColor: dialog.surfaceTintColor,
      insetAnimationDuration: dialog.insetAnimationDuration,
      insetAnimationCurve: dialog.insetAnimationCurve,
      insetPadding: dialog.insetPadding,
      clipBehavior: dialog.clipBehavior,
      shape: dialog.shape,
      alignment: dialog.alignment,
      constraints: dialog.constraints,
      semanticsRole: dialog.semanticsRole,
      child: RiderBizGradientSurface(
        color: dialog.backgroundColor ?? theme.backgroundColor,
        shape: dialog.shape ?? theme.shape ?? const RoundedRectangleBorder(),
        child: dialog.child!,
      ),
    );
  }
}

Future<T?> showRiderBizGradientBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = false,
  bool? showDragHandle,
  AnimationStyle? sheetAnimationStyle,
  Color? backgroundColor,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: isScrollControlled,
  useSafeArea: useSafeArea,
  showDragHandle: showDragHandle,
  sheetAnimationStyle: sheetAnimationStyle,
  backgroundColor: backgroundColor,
  builder: (context) => RiderBizGradientSurface(
    color:
        backgroundColor ?? Theme.of(context).bottomSheetTheme.backgroundColor,
    shape:
        Theme.of(context).bottomSheetTheme.shape ??
        const RoundedRectangleBorder(),
    child: builder(context),
  ),
);
