import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Shared toolbar geometry; the painted logo spans one third of screen width.
abstract final class RiderBizHeader {
  static const double baseHeight = 56;
  static const double logoWidthFraction = 1 / 3;
  static const double logoAspectRatio = 1024 / 196;
  static const double titleSpacing = 16;

  static double logoWidth(BuildContext context) =>
      MediaQuery.sizeOf(context).width * logoWidthFraction;

  static double logoHeight(BuildContext context) =>
      logoWidth(context) / logoAspectRatio;

  static double leadingLogoWidth(BuildContext context) => logoWidth(context) + 24;

  static double toolbarHeight(BuildContext context) => math.max(
    math.max(baseHeight, logoHeight(context) + 16),
    baseHeight * MediaQuery.textScalerOf(context).scale(14) / 14,
  );
}
