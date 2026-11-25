import 'package:flutter/material.dart';

import 'riderbiz_palette.dart';

/// Static, theme-aware fills. The first stop retains the assigned color.
abstract final class RiderBizGradients {
  static Color _tint(RiderBizPalette palette, Color base, double alpha) {
    final tint = palette == RiderBizPalette.dark ? palette.aquaInk : RiderBizPalette.aqua;
    var strength = alpha;
    var result = Color.alphaBlend(tint.withValues(alpha: strength), base);
    double contrast(Color text, Color background) {
      final a = text.computeLuminance(), b = background.computeLuminance();
      return a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
    }
    for (var attempt = 0; attempt < 30; attempt++) {
      if (contrast(palette.aquaInk, result) >= 4.5 &&
          contrast(palette.foreground, result) >= 4.5) {
        return result;
      }
      strength *= .8;
      result = Color.alphaBlend(tint.withValues(alpha: strength), base);
    }
    return base;
  }

  static LinearGradient panel(
    RiderBizPalette palette, {
    Color? base,
    double opacity = 1,
  }) {
    final background = base ?? palette.surface;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      stops: const [0, .45, 1],
      colors: [
        _tint(palette, background, .09)
            .withValues(alpha: opacity),
        background.withValues(alpha: opacity),
        _tint(palette, background, .16)
            .withValues(alpha: opacity),
      ],
    );
  }

  static LinearGradient finance(RiderBizPalette palette) {
    final dark = palette == RiderBizPalette.dark;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [palette.surface, _tint(palette, palette.surface, dark ? .26 : .16)],
    );
  }

  /// Concentrated corner highlight for the approved compact team cards.
  static RadialGradient teamCard(RiderBizPalette palette) {
    final base = palette == RiderBizPalette.dark ? RiderBizPalette.graphite : palette.surface;
    return RadialGradient(center: Alignment.topRight, radius: 1.6, stops: const [0, .55, 1],
      colors: [_tint(palette, base, .26), _tint(palette, base, .05), base]);
  }

  static Color foregroundOn(Color base) {
    double contrast(Color text) {
      final a = text.computeLuminance(), b = base.computeLuminance();
      return a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
    }

    return contrast(RiderBizPalette.midnight) > contrast(RiderBizPalette.cloud)
        ? RiderBizPalette.midnight
        : RiderBizPalette.cloud;
  }

  static LinearGradient colored(Color base, {required Color foreground}) {
    final lightText = foreground.computeLuminance() > base.computeLuminance();
    final shade = Color.alphaBlend(
      (lightText ? Colors.black : Colors.white).withValues(alpha: .38),
      base.withValues(alpha: 1),
    ).withValues(alpha: base.a);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [base, shade],
    );
  }

  /// Background layer keeps the original button, hit area, ripple and states.
  static ButtonLayerBuilder button(Color base, Color foreground) =>
      (context, states, child) {
        if (states.contains(WidgetState.disabled)) {
          return child ?? const SizedBox.shrink();
        }
        final widget = context.widget;
        final style = widget is ButtonStyleButton ? widget.style : null;
        final actualBase = style?.backgroundColor?.resolve(states) ?? base;
        final actualForeground =
            style?.foregroundColor?.resolve(states) ?? foreground;
        if (actualBase.a == 0) return child ?? const SizedBox.shrink();
        return Ink(
          decoration: BoxDecoration(
            gradient: colored(actualBase, foreground: actualForeground),
          ),
          child: child,
        );
      };
}
