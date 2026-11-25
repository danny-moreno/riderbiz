import 'package:flutter/material.dart';

/// Replace the visible Android page directly: never blend or transform pages.
/// Animations inside each page and modal dialogs keep their existing behavior.
class RiderBizPageTransitionsBuilder extends PageTransitionsBuilder {
  const RiderBizPageTransitionsBuilder();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
