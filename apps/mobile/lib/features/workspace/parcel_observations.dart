import 'package:flutter/material.dart';

import '../../theme/riderbiz_palette.dart';

/// RB-RUTA-041 (approved by Danny, 03/12/2026): what the rider notes about
/// the package while reading it. Only about the package, never about the
/// recipient: one-tap tags and a short optional text.
const parcelObservationTags = <String, ({String label, String one, String many})>{
  'bulky': (label: 'Voluminoso', one: 'voluminoso', many: 'voluminosos'),
  'fragile': (label: 'Frágil', one: 'frágil', many: 'frágiles'),
  'heavy': (label: 'Pesado', one: 'pesado', many: 'pesados'),
  'bag': (label: 'Bolsa', one: 'una bolsa', many: 'bolsas'),
  'envelope': (label: 'Sobre', one: 'un sobre', many: 'sobres'),
};

const parcelObservationMaxLength = 60;

/// The text is never read aloud when it could hold a phone number or an
/// email address (6 or more digits in a row, or «@»).
bool speakableObservation(String text) =>
    text.trim().isNotEmpty && !RegExp(r'\d{6,}|@').hasMatch(text.replaceAll(RegExp(r'[\s.-]'), ''));

List<String> observationTagsOf(Map<String, dynamic> job) => [
  for (final tag in job['observationTags'] as List? ?? const [])
    if (tag is String && parcelObservationTags.containsKey(tag)) tag,
];

/// The note icon of the «Leído» strip: 48 dp, no text, read by TalkBack as
/// «Observaciones del paquete». Filled when the package already has one.
class ParcelObservationButton extends StatelessWidget {
  const ParcelObservationButton({required this.onPressed, this.filled = false, super.key});
  final VoidCallback onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: filled ? 'Observaciones del paquete, con observación' : 'Observaciones del paquete',
    excludeSemantics: true,
    child: SizedBox(width: 48, height: 48, child: OutlinedButton(
      key: const ValueKey('reading-observations'),
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.zero,
        foregroundColor: RiderBizColors.financeDark,
        side: const BorderSide(color: Color(0x99F7F8FC)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Icon(filled ? Icons.sticky_note_2 : Icons.sticky_note_2_outlined, size: 26),
    )),
  );
}

/// Bottom sheet with the tags and the optional text. A tag saves and closes
/// at once (2 taps from the reading); the text is saved with «Guardar».
Future<({List<String> tags, String text})?> showParcelObservationSheet(
  BuildContext context, {List<String> tags = const [], String text = ''}) =>
    showModalBottomSheet<({List<String> tags, String text})>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _ObservationSheet(tags: tags, text: text),
    );

class _ObservationSheet extends StatefulWidget {
  const _ObservationSheet({required this.tags, required this.text});
  final List<String> tags;
  final String text;
  @override
  State<_ObservationSheet> createState() => _ObservationSheetState();
}

class _ObservationSheetState extends State<_ObservationSheet> {
  late final _tags = {...widget.tags};
  late final _text = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() => Navigator.pop(context, (tags: [
    for (final tag in parcelObservationTags.keys) if (_tags.contains(tag)) tag,
  ], text: _text.text.trim()));

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Observaciones del paquete', style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final entry in parcelObservationTags.entries)
          FilterChip(
            key: ValueKey('observation-tag-${entry.key}'),
            label: Text(entry.value.label),
            selected: _tags.contains(entry.key),
            onSelected: (on) {
              setState(() => on ? _tags.add(entry.key) : _tags.remove(entry.key));
              // Adding a tag is the usual case: it saves and closes at once.
              if (on && _text.text.trim() == widget.text.trim()) _done();
            },
          ),
      ]),
      const SizedBox(height: 14),
      TextField(
        key: const ValueKey('observation-text'),
        controller: _text,
        maxLength: parcelObservationMaxLength,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          labelText: 'Otra observación (opcional)',
          helperText: 'Solo sobre el paquete. No escribas nombres ni teléfonos.',
          helperMaxLines: 2,
        ),
      ),
      const SizedBox(height: 12),
      FilledButton(key: const ValueKey('observation-save'), onPressed: _done,
          child: const Text('Guardar')),
    ]),
  );
}
