import 'package:flutter/material.dart';

import 'workspace_components.dart';

const defaultLoadZoneColors = [
  rbAqua,
  rbVolt,
  Color(0xFF9AB5D9),
  Color(0xFFE7AE82),
];

Color loadZoneColor(
  List<Map<String, dynamic>> zones,
  String label,
  int fallbackIndex,
) {
  final match = zones
      .where(
        (z) => [
          z['label'],
          z['id'],
          z['name'],
        ].any((v) => v?.toString().trim() == label.trim()),
      )
      .firstOrNull;
  final saved = match?['color'];
  return saved is int && saved >= 0 && saved <= 0xFFFFFFFF
      ? Color(saved)
      : defaultLoadZoneColors[fallbackIndex % defaultLoadZoneColors.length];
}

class ZoneLoadCard extends StatelessWidget {
  const ZoneLoadCard({
    required this.label,
    required this.count,
    required this.color,
    super.key,
  });
  final String label;
  final int count;
  final Color color;
  static Color foregroundOn(Color color, Color surface) {
    final background = Color.alphaBlend(color, surface).computeLuminance();
    double contrast(Color text) {
      final foreground = text.computeLuminance();
      return foreground > background
          ? (foreground + .05) / (background + .05)
          : (background + .05) / (foreground + .05);
    }

    final brand = contrast(rbMidnight) >= contrast(rbCloud)
        ? rbMidnight
        : rbCloud;
    if (contrast(brand) >= 4.5) return brand;
    return contrast(Colors.black) >= contrast(Colors.white)
        ? Colors.black
        : Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    final text = foregroundOn(color, Theme.of(context).colorScheme.surface);
    return WorkPanel(
      color: color,
      accent: color,
      panelKey: ValueKey('load-zone-$label'),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: text),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Zona $label',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: text,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '$count ${count == 1 ? 'paquete previsto' : 'paquetes previstos'}',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
