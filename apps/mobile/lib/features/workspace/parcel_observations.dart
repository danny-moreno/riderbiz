import 'package:flutter/material.dart';

import '../../theme/riderbiz_palette.dart';

/// RB-RUTA-041 (approved by Danny, 03/12/2026): what the rider notes about
/// the package while reading it. Only about the package, never about the
/// recipient: one-tap tags and a short optional text.
const parcelObservationTags = <String, ({String label, String one, String many})>{
  // F4 (Danny, 05-12-2026): urgent deliveries are rare, so they are noted
  // here while reading instead of a separate step. The optimiser puts them
  // first; it never applies on its own.
  'urgent': (label: 'Urgente', one: 'urgente', many: 'urgentes'),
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

/// F4 (Danny, 05-12-2026): time window noted while reading. For a delivery,
/// «Franja»; for a pickup, «Hora límite» or a slot. Minutes of the day; with
/// no [from] it is «before [to]». Only about the package.
class ParcelWindow {
  const ParcelWindow({this.from, required this.to});
  final int? from;
  final int to;

  static String clock(int minutes) =>
      '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}';
  static int? _minutes(Object? value) =>
      value is int && value >= 0 && value < 24 * 60 ? value : null;

  static ParcelWindow? of(Map job) {
    final raw = job['parcelWindow'];
    if (raw is! Map) return null;
    final to = _minutes(raw['to']);
    final from = _minutes(raw['from']);
    if (to == null || (from != null && from >= to)) return null;
    return ParcelWindow(from: from, to: to);
  }

  Map<String, int> toJson() => {'from': ?from, 'to': to};

  /// «Antes de las 14:00» or «De 9:00 a 14:00».
  String get label => from == null
      ? 'Antes de las ${clock(to)}' : 'De ${clock(from!)} a ${clock(to)}';

  @override
  bool operator ==(Object other) =>
      other is ParcelWindow && other.from == from && other.to == to;
  @override
  int get hashCode => Object.hash(from, to);
}

const deliveryWindowPresets = [
  ParcelWindow(to: 10 * 60), ParcelWindow(to: 14 * 60),
  ParcelWindow(from: 9 * 60, to: 14 * 60), ParcelWindow(from: 16 * 60, to: 20 * 60),
];
const pickupWindowPresets = [
  ParcelWindow(to: 13 * 60), ParcelWindow(to: 18 * 60),
  ParcelWindow(from: 9 * 60, to: 14 * 60), ParcelWindow(from: 16 * 60, to: 20 * 60),
];

/// The tightest window of a stop: the earliest end.
ParcelWindow? stopWindowOf(Iterable<Map> jobs) {
  ParcelWindow? best;
  for (final job in jobs) {
    final w = ParcelWindow.of(job);
    if (w != null && (best == null || w.to < best.to)) best = w;
  }
  return best;
}

typedef ParcelObservation = ({List<String> tags, String text, ParcelWindow? window});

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

/// Bottom sheet with the tags, the window and the optional text. A tag or a
/// window shortcut saves and closes at once (2 or 3 taps from the reading);
/// the text is saved with «Guardar».
Future<ParcelObservation?> showParcelObservationSheet(
  BuildContext context, {List<String> tags = const [], String text = '',
  ParcelWindow? window, bool pickup = false}) =>
    showModalBottomSheet<ParcelObservation>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _ObservationSheet(tags: tags, text: text,
          window: window, pickup: pickup),
    );

class _ObservationSheet extends StatefulWidget {
  const _ObservationSheet({required this.tags, required this.text,
    required this.window, required this.pickup});
  final List<String> tags;
  final String text;
  final ParcelWindow? window;
  final bool pickup;
  @override
  State<_ObservationSheet> createState() => _ObservationSheetState();
}

class _ObservationSheetState extends State<_ObservationSheet> {
  late final _tags = {...widget.tags};
  late final _text = TextEditingController(text: widget.text);
  late ParcelWindow? _window = widget.window;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() => Navigator.pop(context, (tags: [
    for (final tag in parcelObservationTags.keys) if (_tags.contains(tag)) tag,
  ], text: _text.text.trim(), window: _window));

  bool get _textUnchanged => _text.text.trim() == widget.text.trim();

  Future<void> _otherWindow() async {
    final from = await showTimePicker(context: context,
        initialTime: const TimeOfDay(hour: 9, minute: 0),
        helpText: widget.pickup ? 'Desde (opcional)' : 'Franja desde (opcional)',
        cancelText: 'Sin hora de inicio');
    if (!mounted) return;
    final to = await showTimePicker(context: context,
        initialTime: TimeOfDay(hour: (from?.hour ?? 12) + 2, minute: from?.minute ?? 0),
        helpText: widget.pickup ? 'Hora límite' : 'Franja hasta');
    if (!mounted || to == null) return;
    final end = to.hour * 60 + to.minute;
    final start = from == null ? null : from.hour * 60 + from.minute;
    if (start != null && start >= end) return;
    setState(() => _window = ParcelWindow(from: start, to: end));
    if (_textUnchanged) _done();
  }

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
              if (on && _textUnchanged) _done();
            },
          ),
      ]),
      const SizedBox(height: 14),
      Text(widget.pickup ? 'Hora límite o franja de recogida' : 'Franja de entrega',
          style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (i, preset) in (widget.pickup ? pickupWindowPresets : deliveryWindowPresets).indexed)
          ChoiceChip(
            key: ValueKey('observation-window-$i'),
            label: Text(preset.label),
            selected: _window == preset,
            onSelected: (on) {
              setState(() => _window = on ? preset : null);
              if (on && _textUnchanged) _done();
            },
          ),
        ChoiceChip(
          key: const ValueKey('observation-window-other'),
          label: Text(_window != null && !(widget.pickup ? pickupWindowPresets : deliveryWindowPresets).contains(_window)
              ? _window!.label : 'Otra'),
          selected: _window != null && !(widget.pickup ? pickupWindowPresets : deliveryWindowPresets).contains(_window),
          onSelected: (_) => _otherWindow(),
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
