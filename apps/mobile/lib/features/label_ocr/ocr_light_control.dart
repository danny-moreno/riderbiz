import 'package:flutter/material.dart';

import 'ocr_light_policy.dart';
import 'riderbiz_motion.dart';

class OcrLightControl extends StatelessWidget {
  const OcrLightControl({
    super.key,
    required this.mode,
    required this.isOn,
    required this.onChanged,
    this.enabled = true,
    this.available = true,
  });

  final OcrLightMode mode;
  final bool isOn;
  final bool enabled;
  final bool available;
  final ValueChanged<OcrLightMode> onChanged;

  String get label => !available
      ? 'Luz no disponible'
      : switch (mode) {
          OcrLightMode.auto =>
            isOn ? 'Luz automática, encendida' : 'Luz automática, en espera',
          OcrLightMode.on => 'Luz encendida',
          OcrLightMode.off => 'Luz apagada',
        };

  IconData get _icon => !available
      ? Icons.flash_off_rounded
      : switch (mode) {
          OcrLightMode.auto => Icons.flash_auto_rounded,
          OcrLightMode.on => Icons.flash_on_rounded,
          OcrLightMode.off => Icons.flash_off_rounded,
        };

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      listTileTheme: Theme.of(context).listTileTheme
          .copyWith(iconColor: RiderBizMotion.volt),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: SizedBox.square(
        key: const ValueKey('ocr-light-round-button'),
        dimension: 48,
        child: Material(
          color: RiderBizMotion.midnight,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: PopupMenuButton<OcrLightMode>(
            key: const ValueKey('ocr-light-control'),
            enabled: enabled,
            tooltip: 'Iluminación: $label',
            initialValue: mode,
            position: PopupMenuPosition.under,
            offset: const Offset(0, 8),
            padding: EdgeInsets.zero,
            splashRadius: 24,
            color: RiderBizMotion.midnight,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            icon: Icon(
              _icon,
              color: !available
                  ? RiderBizMotion.cloud
                  : isOn
                  ? RiderBizMotion.volt
                  : RiderBizMotion.aqua,
              size: 24,
            ),
            onSelected: onChanged,
            itemBuilder: (context) => [
              for (final choice in const {
                OcrLightMode.auto: 'Automática',
                OcrLightMode.on: 'Encendida',
                OcrLightMode.off: 'Apagada',
              }.entries)
                CheckedPopupMenuItem<OcrLightMode>(
                  value: choice.key,
                  checked: choice.key == mode,
                  child: Text(
                    choice.value,
                    style: const TextStyle(color: RiderBizMotion.cloud),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
