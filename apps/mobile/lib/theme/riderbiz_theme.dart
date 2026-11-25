import 'package:flutter/material.dart';

import 'riderbiz_palette.dart';
import 'riderbiz_header.dart';
import 'riderbiz_page_transitions.dart';

const ink = RiderBizPalette.midnight,
    teal = RiderBizPalette.aqua,
    lime = RiderBizPalette.volt,
    surface = RiderBizPalette.cloud;

ThemeData riderBizTheme({Brightness brightness = Brightness.light}) {
  final dark = brightness == Brightness.dark;
  final palette = RiderBizPalette.forBrightness(brightness);
  final colors = dark ? RiderBizColors.dark : RiderBizColors.light;
  final background = palette.background;
  final card = palette.surface;
  final foreground = palette.foreground;
  final muted = palette.muted;
  final border = palette.border;
  final soft = palette.soft;
  final aquaInk = colors.finance;
  final scheme = ColorScheme.fromSeed(
    seedColor: RiderBizPalette.night,
    brightness: brightness,
    primary: aquaInk,
    onPrimary: dark ? ink : Colors.white,
    secondary: lime,
    onSecondary: ink,
    primaryContainer: soft,
    onPrimaryContainer: foreground,
    surfaceContainerLowest: card,
    surfaceContainerLow: card,
    surfaceContainer: card,
    surfaceContainerHigh: soft,
    surfaceContainerHighest: soft,
    onSurfaceVariant: muted,
    outline: colors.outline,
    outlineVariant: border,
    surface: card,
    onSurface: foreground,
  );
  return ThemeData(
    useMaterial3: true,
    pageTransitionsTheme: PageTransitionsTheme(builders: {
      ...(const PageTransitionsTheme()).builders,
      TargetPlatform.android: const RiderBizPageTransitionsBuilder(),
    }),
    fontFamily: 'Poppins',
    brightness: brightness,
    textTheme: TextTheme(
      headlineLarge: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: foreground,
      ),
      headlineMedium: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: foreground,
      ),
      headlineSmall: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: foreground,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: foreground,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: foreground,
      ),
      titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      bodyLarge: TextStyle(fontSize: 15, height: 1.45),
      bodyMedium: TextStyle(fontSize: 14, height: 1.45),
      bodySmall: TextStyle(fontSize: 12, height: 1.4),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      labelMedium: TextStyle(fontSize: 12),
      labelSmall: TextStyle(fontSize: 11),
    ),
    scaffoldBackgroundColor: background,
    colorScheme: scheme,
    extensions: [colors],
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.finance,
      linearTrackColor: colors.routeTrack,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
      ),
    ),
    dividerColor: border,
    appBarTheme: AppBarTheme(
      toolbarHeight: RiderBizHeader.baseHeight,
      titleSpacing: RiderBizHeader.titleSpacing,
      backgroundColor: background,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 20,
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        foregroundColor: scheme.onSecondary,
        disabledForegroundColor: scheme.onSurfaceVariant,
        disabledBackgroundColor: scheme.onSurface.withValues(alpha: .08),
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ).copyWith(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(alpha: .08);
          }
          if (states.contains(WidgetState.pressed)) {
            return Color.alphaBlend(
              scheme.onSecondary.withValues(alpha: .12),
              scheme.secondary,
            );
          }
          return scheme.secondary;
        }),
        side: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? BorderSide(color: colors.focus, width: 2)
              : BorderSide.none,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        foregroundColor: scheme.onSurface,
      ).copyWith(
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return BorderSide(color: scheme.outlineVariant);
          }
          if (states.contains(WidgetState.focused)) {
            return BorderSide(color: colors.focus, width: 2);
          }
          return BorderSide(color: scheme.outline);
        }),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: Color.alphaBlend(
        scheme.onSurface.withValues(alpha: .09),
        scheme.surface,
      ),
      iconTheme: WidgetStatePropertyAll(
        IconThemeData(color: scheme.onSurface),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'Poppins',
          fontSize: 11,
          color: scheme.onSurface,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w400,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: border),
      ),
    ),
    iconTheme: IconThemeData(color: aquaInk, size: 22),
    listTileTheme: ListTileThemeData(
      iconColor: aquaInk,
      titleTextStyle: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: scheme.onSurface,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 12,
        height: 1.4,
        color: scheme.onSurfaceVariant,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: soft,
      selectedColor: lime,
      checkmarkColor: ink,
      labelStyle: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 12,
        color: WidgetStateColor.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? ink : scheme.onSurface,
        ),
      ),
      secondaryLabelStyle: const TextStyle(
        fontFamily: 'Poppins',
        fontSize: 12,
        color: ink,
      ),
      side: BorderSide(color: border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      alignLabelWithHint: true,
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      labelStyle: TextStyle(fontSize: 13, color: aquaInk),
      floatingLabelStyle: TextStyle(fontSize: 13, color: aquaInk),
      helperStyle: TextStyle(fontSize: 12, height: 1.4),
      helperMaxLines: 3,
      errorMaxLines: 3,
      filled: true,
      fillColor: card,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.focus, width: 2),
      ),
    ),
  );
}
