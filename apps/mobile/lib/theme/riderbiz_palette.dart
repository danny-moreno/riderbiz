import 'package:flutter/material.dart';

/// Corporate colors and interface roles from the Flutter color rules v1.1
/// (docs/design/RB-COLOR-v1.1-reglas-color-flutter.md).
/// Vehicle zone colors and reading success/error colors remain independent.
class RiderBizPalette {
  const RiderBizPalette._({
    required this.background,
    required this.surface,
    required this.foreground,
    required this.muted,
    required this.border,
    required this.soft,
    required this.aquaInk,
    required this.fiscal,
    required this.chartExpense,
    required this.shortcuts,
  });

  static const midnight = Color(0xFF102D33);
  static const aqua = Color(0xFF22C8B7);
  static const volt = Color(0xFFB9F227);
  static const cloud = Color(0xFFF6F8F7);

  static const graphite = Color(0xFF172125);

  // App surfaces from the approved visual reference. The constants above
  // still describe the logo, primary action and branded illustrations.
  static const night = Color(0xFF030D2C);
  static const paper = Color(0xFFFAFAFA);
  static const navyInk = Color(0xFF080F27);
  static const frost = Color(0xFFF7F8FC);

  // Proposal (Danny, 05-12-2026): stops delivered on foot from one parking
  // place get their own colour, used nowhere else (Volt marks pickups, the
  // status colours mark results). Magenta: #A3196F on white 7:1 and on the
  // light card tints ≥ 6:1; #FF8AD8 on #091739 9:1.
  static const walkLight = Color(0xFFA3196F);
  static const walkDark = Color(0xFFFF8AD8);
  static Color walk(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? walkDark : walkLight;

  final Color background,
      surface,
      foreground,
      muted,
      border,
      soft,
      aquaInk,
      fiscal,
      chartExpense;
  final List<Color> shortcuts;

  static const light = RiderBizPalette._(
    background: paper,
    surface: Colors.white,
    foreground: navyInk,
    muted: Color(0xFF4A566D),
    border: Color(0xFFBEC7D5),
    soft: Color(0xFFECF0F6),
    aquaInk: RiderBizColors.financeLight,
    fiscal: Color(0xFFEAF2F5),
    chartExpense: Color(0xFF4A566D),
    shortcuts: [
      midnight,
      Color(0xFFC6EEE7),
      Color(0xFFDDF59F),
      Color(0xFF175057),
    ],
  );
  static const dark = RiderBizPalette._(
    background: night,
    surface: Color(0xFF091739),
    foreground: frost,
    muted: Color(0xFFC1CBE0),
    border: Color(0xFF2F4067),
    soft: Color(0xFF303D56),
    aquaInk: RiderBizColors.financeDark,
    fiscal: Color(0xFF18344A),
    chartExpense: Color(0xFFC1CBE0),
    shortcuts: [
      Color(0xFF1D464D),
      Color(0xFF9FE5D9),
      Color(0xFFDDF59F),
      Color(0xFF225B62),
    ],
  );

  static RiderBizPalette forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
  static RiderBizPalette of(BuildContext context) =>
      forBrightness(Theme.of(context).brightness);
}

/// Interface colors from RiderBiz_Flutter_Color_Tokens_v1.0.json.
class RiderBizColors extends ThemeExtension<RiderBizColors> {
  const RiderBizColors({
    required this.outline,
    required this.focus,
    required this.routeProgress,
    required this.routeTrack,
    required this.finance,
    required this.delivered,
    required this.pending,
    required this.rescheduled,
  });

  final Color outline, focus, routeProgress, routeTrack, finance, delivered, pending, rescheduled;

  static const financeLight = Color(0xFF007A6F);
  static const financeDark = Color(0xFF00F0F0);
  static const light = RiderBizColors(
    outline: RiderBizPalette.navyInk,
    focus: RiderBizPalette.navyInk,
    routeProgress: Color(0xFF08244E),
    routeTrack: Color(0xFFD4DAE4),
    finance: financeLight,
    delivered: Color(0xFF137A35),
    pending: Color(0xFF946000),
    rescheduled: Color(0xFF1266A6),
  );
  static const dark = RiderBizColors(
    outline: RiderBizPalette.frost,
    focus: RiderBizPalette.frost,
    routeProgress: Color(0xFFE5EBF4),
    routeTrack: Color(0xFF4A5974),
    finance: financeDark,
    delivered: Color(0xFF71E58A),
    pending: Color(0xFFFFC55A),
    rescheduled: Color(0xFFCFB5FF),
  );

  static RiderBizColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<RiderBizColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  RiderBizColors copyWith({
    Color? outline,
    Color? focus,
    Color? routeProgress,
    Color? routeTrack,
    Color? finance,
    Color? delivered,
    Color? pending,
    Color? rescheduled,
  }) => RiderBizColors(
    outline: outline ?? this.outline,
    focus: focus ?? this.focus,
    routeProgress: routeProgress ?? this.routeProgress,
    routeTrack: routeTrack ?? this.routeTrack,
    finance: finance ?? this.finance,
    delivered: delivered ?? this.delivered,
    pending: pending ?? this.pending,
    rescheduled: rescheduled ?? this.rescheduled,
  );

  @override
  RiderBizColors lerp(covariant RiderBizColors? other, double t) {
    if (other == null) return this;
    return RiderBizColors(
      outline: Color.lerp(outline, other.outline, t)!,
      focus: Color.lerp(focus, other.focus, t)!,
      routeProgress: Color.lerp(routeProgress, other.routeProgress, t)!,
      routeTrack: Color.lerp(routeTrack, other.routeTrack, t)!,
      finance: Color.lerp(finance, other.finance, t)!,
      delivered: Color.lerp(delivered, other.delivered, t)!,
      pending: Color.lerp(pending, other.pending, t)!,
      rescheduled: Color.lerp(rescheduled, other.rescheduled, t)!,
    );
  }
}
