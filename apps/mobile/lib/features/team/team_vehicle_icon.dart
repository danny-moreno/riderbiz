import 'package:flutter/material.dart';

import '../../theme/riderbiz_truck_icon.dart';

/// Compatibility slot for the existing screen; RB Operativo keeps its colors.
class TeamVehicleIcon extends StatelessWidget {
  const TeamVehicleIcon({required this.color, super.key});
  final Color color;

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: RiderBizTruckIcon(width: 26, height: 22),
  );
}
