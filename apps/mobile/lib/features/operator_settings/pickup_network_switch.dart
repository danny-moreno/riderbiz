import 'package:flutter/material.dart';

import '../../theme/riderbiz_palette.dart';
import '../operator_identification/pickup_networks.dart';

/// RB-PUNTO-001 (approved by Danny, 02/12/2026): under an operator with a
/// pickup-point network, one tap switches on «Entrego en `<red>`». Off by
/// default. When on, the card of a package left for later shows the
/// network's button.
class PickupNetworkSwitch extends StatelessWidget {
  const PickupNetworkSwitch({required this.network, required this.value,
    required this.onChanged, super.key});
  final PickupNetwork network;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = RiderBizColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final tone = Theme.of(context).brightness == Brightness.dark ? .12 : .07;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: Color.alphaBlend(colors.finance.withValues(alpha: tone), scheme.surface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.finance.withValues(alpha: .45))),
        clipBehavior: Clip.antiAlias,
        child: SwitchListTile(
          key: ValueKey('pickup-network-${network.id}'),
          value: value,
          onChanged: onChanged,
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          secondary: Icon(Icons.storefront_outlined, color: colors.finance),
          title: Text(network.switchLabel,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}
