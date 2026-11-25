import 'package:flutter/material.dart';

import '../features/onboarding/riderbiz_bubble_frame.dart';

/// One bottom-spacing rule for actions above the existing minimize control.
/// Its 48 dp touch target is owned by the frame, never overlapped or shortened.
abstract final class RiderBizActionSpacing {
  static bool hasMinimize(BuildContext context) =>
      RiderBizBubbleDock.hasMinimizeOf(context);

  static bool safeAreaBottom(BuildContext context) => !hasMinimize(context);

  static double bottom(BuildContext context, {
    double fallback = 12,
    bool includeSystemPadding = false,
  }) {
    if (hasMinimize(context)) {
      return 0;
    }
    return fallback + (includeSystemPadding ? MediaQuery.paddingOf(context).bottom : 0);
  }
}
