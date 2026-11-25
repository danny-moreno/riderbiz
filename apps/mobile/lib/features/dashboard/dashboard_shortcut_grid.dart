import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/riderbiz_truck_icon.dart';

import '../../theme/riderbiz_gradients.dart';
import '../../theme/riderbiz_palette.dart';

class DashboardShortcut {
  const DashboardShortcut(this.id, this.label, this.icon);
  final String id, label;
  final IconData icon;

  String get displayLabel => switch (id) {
    'profile' => 'Mi perfil',
    'admin' => 'Mi cuenta',
    'accounts' => 'Cuentas',
    'reports' => 'Informes',
    'team' => 'Equipo',
    _ => label,
  };
}

/// Equal cards, including wrapped labels and the device's text scale.
class DashboardShortcutGrid extends StatelessWidget {
  const DashboardShortcutGrid({
    required this.shortcuts,
    required this.onSelected,
    super.key,
  });
  final List<DashboardShortcut> shortcuts;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = 8.0;
      const horizontalPadding = 2.0;
      // Reserve both the inset and the focused border when measuring text.
      const horizontalInset = horizontalPadding * 2 + 4;
      final textScaler = MediaQuery.textScalerOf(context);
      final baseStyle = Theme.of(context).textTheme.labelLarge!.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 1.3,
      );
      TextPainter measure(String text, TextStyle style, {double? maxWidth}) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: Directionality.of(context),
          textAlign: TextAlign.center,
          textScaler: textScaler,
          locale: Localizations.maybeLocaleOf(context),
        )..layout(maxWidth: maxWidth ?? double.infinity);
        return painter;
      }
      double longestWordWidth(TextStyle style) {
        var longest = 0.0;
        for (final shortcut in shortcuts) {
          for (final word in shortcut.displayLabel.split(RegExp(r'\s+'))) {
            final painter = measure(word, style);
            longest = math.max(longest, painter.width);
            painter.dispose();
          }
        }
        return longest;
      }
      final minimumCardWidth = math.max(
        math.max(76.0, textScaler.scale(13) * 5),
        longestWordWidth(baseStyle.copyWith(fontSize: 11)) + horizontalInset,
      );
      // The approved phone layout keeps four shortcuts together. Long action
      // names use compact display labels, without changing their destinations.
      final compactRow = shortcuts.length == 4 &&
          box.maxWidth >= 240 && textScaler.scale(13) <= 13 * 1.3;
      final preferredColumns = compactRow ||
              box.maxWidth >= minimumCardWidth * 4 + gap * 3
          ? 4
          : shortcuts.length == 3 &&
                box.maxWidth >= minimumCardWidth * 3 + gap * 2
          ? 3
          : box.maxWidth >= minimumCardWidth * 2 + gap
          ? 2
          : 1;
      final columns = math.min(math.max(1, shortcuts.length), preferredColumns);
      // Small slack prevents floating-point rounding from wrapping the last card.
      final width = (box.maxWidth - gap * (columns - 1)) / columns - .01;
      final labelWidth = math.max(1.0, width - horizontalInset);
      var fontSize = 13.0;
      while (fontSize > 10 &&
          longestWordWidth(baseStyle.copyWith(fontSize: fontSize)) > labelWidth) {
        fontSize -= .5;
      }
      final labelStyle = baseStyle.copyWith(fontSize: fontSize);
      var labelHeight = 0.0;
      for (final shortcut in shortcuts) {
        final painter = measure(shortcut.displayLabel, labelStyle, maxWidth: labelWidth);
        labelHeight = math.max(labelHeight, painter.height);
        painter.dispose();
      }
      final height = math.max(104.0, 24 + 28 + 8 + labelHeight);
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final shortcut in shortcuts)
            SizedBox(
              width: width,
              height: height,
              child: Builder(
                builder: (context) {
                  final scheme = Theme.of(context).colorScheme;
                  return OutlinedButton(
                    key: ValueKey('quick-shortcut-${shortcut.id}'),
                    onPressed: () => onSelected(shortcut.id),
                    style: OutlinedButton.styleFrom(
                      alignment: Alignment.center,
                      backgroundColor: scheme.surface,
                      foregroundColor: scheme.onSurface,
                      padding: const EdgeInsets.symmetric(
                        horizontal: horizontalPadding,
                        vertical: 10,
                      ),
                      side: BorderSide(color: Theme.of(context).dividerColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: labelStyle,
                    ).copyWith(
                      backgroundBuilder: (context, states, child) => Ink(
                        decoration: BoxDecoration(
                          gradient: RiderBizGradients.panel(RiderBizPalette.of(context)),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: child,
                      ),
                      side: WidgetStateProperty.resolveWith((states) {
                        return states.contains(WidgetState.focused)
                            ? BorderSide(color: scheme.onSurface, width: 2)
                            : BorderSide(color: Theme.of(context).dividerColor);
                      }),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        RiderBizIcon(
                          shortcut.icon,
                          color: scheme.onSurface,
                          size: 28,
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: labelWidth,
                          child: Text(
                            shortcut.displayLabel,
                            semanticsLabel: shortcut.label,
                            style: labelStyle.copyWith(color: scheme.onSurface),
                            textAlign: TextAlign.center,
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      );
    },
  );
}
