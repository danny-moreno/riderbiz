import 'package:flutter/material.dart';

import 'riderbiz_header.dart';

/// Original approved color artwork, selected against the actual surface.
class RiderBizLogo extends StatelessWidget {
  const RiderBizLogo({
    this.width = 170,
    this.height = 40,
    this.backgroundColor,
    super.key,
  });
  static const double drawingScale = .65;
  final double width, height;
  final Color? backgroundColor;
  static String assetOn(Color background) => background.computeLuminance() < .4
      ? 'assets/brand/riderbiz-color-dark.png'
      : 'assets/brand/riderbiz-color-light.png';
  @override
  Widget build(BuildContext context) => Image.asset(
    assetOn(backgroundColor ?? Theme.of(context).scaffoldBackgroundColor),
    width: width * drawingScale,
    height: height * drawingScale,
    fit: BoxFit.contain,
    semanticLabel: 'RiderBiz',
  );
}


/// All toolbar logos share the exact same approved artwork and dimensions.
class RiderBizHeaderLogo extends StatelessWidget {
  const RiderBizHeaderLogo({this.backgroundColor, super.key});
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) => RiderBizLogo(
    width: RiderBizHeader.logoWidth(context) / RiderBizLogo.drawingScale,
    height: RiderBizHeader.logoHeight(context) / RiderBizLogo.drawingScale,
    backgroundColor: backgroundColor,
  );
}
