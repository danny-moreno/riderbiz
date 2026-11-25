import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'riderbiz_truck_icon.dart';

import 'riderbiz_logo.dart';
import 'riderbiz_palette.dart';

/// A single journey, driven by the startup gate. It never delays data loading
/// and becomes a static illustration when reduced motion is enabled.
class RiderBizBrandMotion extends StatelessWidget {
  const RiderBizBrandMotion({required this.progress, super.key});
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    final palette = RiderBizPalette.of(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Column(
      key: const Key('riderbiz-brand-motion'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/brand/riderbiz-isotype.png',
          width: 72,
          height: 72,
          semanticLabel: 'Símbolo de RiderBiz',
        ),
        const SizedBox(height: 16),
        RiderBizLogo(width: 210, height: 46),
        const SizedBox(height: 22),
        SizedBox(
          width: 210,
          height: 54,
          child: LayoutBuilder(
            builder: (context, box) => AnimatedBuilder(
              animation: progress,
              builder: (context, _) {
                final value = reduced
                    ? 1.0
                    : Curves.easeInOutCubic.transform(progress.value);
                return ExcludeSemantics(
                  child: Stack(
                    children: [
                      Positioned(
                        left: 4,
                        right: 4,
                        bottom: 7,
                        height: 3,
                        child: ColoredBox(color: palette.aquaInk),
                      ),
                      for (final fraction in [0.0, .5, 1.0])
                        Positioned(
                          left: (box.maxWidth - 10) * fraction,
                          bottom: 4,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: fraction <= value
                                  ? palette.chartExpense
                                  : palette.border,
                            ),
                          ),
                        ),
                      Positioned(
                        left: math.max(0, box.maxWidth - 38) * value,
                        bottom: 16,
                        child: RiderBizIcon(
                          Icons.local_shipping_outlined,
                          key: const Key('riderbiz-moving-van'),
                          color: palette.aquaInk,
                          size: 34,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final (word, color) in [
              ('Mueve.', palette.foreground),
              ('Entrega.', palette.aquaInk),
              ('Crece.', palette.chartExpense),
            ])
              Text(
                word,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
