import 'package:flutter/material.dart';

/// The approved RB Operativo artwork from corporate identity, unchanged.
/// Theme selects the approved light/dark artwork, preserving its geometry.
class RiderBizTruckIcon extends StatelessWidget {
  const RiderBizTruckIcon({
    this.size = 24,
    this.width,
    this.height,
    this.semanticLabel,
    super.key,
  });

  static const assetName = 'assets/brand/riderbiz-truck-rb-operativo.png';
  static const lightAtlasName = 'assets/brand/riderbiz-truck-approved-board.png';

  // The corporate source includes the light variant in its approval board,
  // rather than in a standalone file. Display precisely that pixel region;
  // keep the board unchanged and do not redraw or recolor the approved mark.
  static const lightRegion = Rect.fromLTWH(1062, 542, 118, 77);
  static const lightAtlasSize = Size(1536, 1024);
  final double size;
  final double? width, height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    return Opacity(
      opacity: IconTheme.of(context).opacity ?? 1,
      child: SizedBox(
        width: width ?? size,
        height: height ?? size,
        child: light
            ? Semantics(
                label: semanticLabel,
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: lightRegion.width,
                    height: lightRegion.height,
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.topLeft,
                        minWidth: lightAtlasSize.width,
                        maxWidth: lightAtlasSize.width,
                        minHeight: lightAtlasSize.height,
                        maxHeight: lightAtlasSize.height,
                        child: Transform.translate(
                          offset: Offset(-lightRegion.left, -lightRegion.top),
                          child: Image.asset(
                            lightAtlasName,
                            width: lightAtlasSize.width,
                            height: lightAtlasSize.height,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.medium,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : Image.asset(
                assetName,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                semanticLabel: semanticLabel,
                excludeFromSemantics: semanticLabel == null,
              ),
      ),
    );
  }
}

/// Existing IconData-based menus also resolve every vehicle symbol to the
/// approved asset. Other symbols keep their existing Material rendering.
class RiderBizIcon extends StatelessWidget {
  const RiderBizIcon(this.icon, {
    this.size,
    this.color,
    this.semanticLabel,
    super.key,
  });

  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  static bool isTruck(IconData? icon) => const <IconData>[
    Icons.local_shipping,
    Icons.local_shipping_outlined,
    Icons.local_shipping_rounded,
    Icons.local_shipping_sharp,
    Icons.airport_shuttle,
    Icons.airport_shuttle_outlined,
    Icons.airport_shuttle_rounded,
    Icons.airport_shuttle_sharp,
  ].contains(icon);

  @override
  Widget build(BuildContext context) => isTruck(icon)
      ? RiderBizTruckIcon(
          size: size ?? IconTheme.of(context).size ?? 24,
          semanticLabel: semanticLabel,
        )
      : Icon(icon, size: size, color: color, semanticLabel: semanticLabel);
}
