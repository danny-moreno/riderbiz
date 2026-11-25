import 'package:flutter/material.dart';

/// Local color selection only; cancelling never changes a zone.
class ZoneColorPicker extends StatefulWidget {
  const ZoneColorPicker({required this.initialColor, super.key});
  final Color initialColor;
  @override
  State<ZoneColorPicker> createState() => _ZoneColorPickerState();
}

class _ZoneColorPickerState extends State<ZoneColorPicker> {
  late Color _color = widget.initialColor.withValues(alpha: 1);
  late final TextEditingController _hex = TextEditingController(text: _text(_color));
  bool _valid = true;
  String _text(Color color) => '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  @override
  void dispose() { _hex.dispose(); super.dispose(); }
  void _channel(int shift, double value) => setState(() {
    final rgb = _color.toARGB32();
    _color = Color(0xFF000000 | ((rgb & 0xFFFFFF) & ~(0xFF << shift)) | (value.round() << shift));
    _hex.text = _text(_color);
    _valid = true;
  });
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Personalizar color'),
    content: SingleChildScrollView(child: SizedBox(width: 300, child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(key: const Key('zone-color-preview'), height: 48, alignment: Alignment.center,
          decoration: BoxDecoration(color: _color, borderRadius: BorderRadius.circular(8)),
          child: Text(_text(_color), style: TextStyle(fontWeight: FontWeight.w600,
            color: _color.computeLuminance() > .179 ? Colors.black : Colors.white))),
        const SizedBox(height: 12),
        TextField(key: const Key('zone-custom-hex'), controller: _hex, maxLength: 7,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(labelText: 'Color HEX', hintText: '#22C8B7',
            errorText: _valid ? null : 'Escribe 6 dígitos: #RRGGBB'),
          onChanged: (text) => setState(() {
            final input = text.trim();
            _valid = RegExp(r'^#?[0-9a-fA-F]{6}$').hasMatch(input);
            if (_valid) _color = Color(0xFF000000 | int.parse(input.replaceFirst('#', ''), radix: 16));
          })),
        for (final entry in const [('Rojo', 16), ('Verde', 8), ('Azul', 0)]) ...[
          Text(entry.$1),
          Slider(key: ValueKey('zone-color-channel-${entry.$2}'), min: 0, max: 255, divisions: 255,
            value: ((_color.toARGB32() >> entry.$2) & 0xFF).toDouble(),
            onChanged: (value) => _channel(entry.$2, value)),
        ],
      ],
    ))),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(key: const Key('zone-apply-custom-color'),
        onPressed: _valid ? () => Navigator.pop(context, _color) : null,
        child: const Text('Aplicar color')),
    ],
  );
}
