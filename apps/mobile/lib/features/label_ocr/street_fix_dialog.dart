import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../postal/address_pattern.dart';
import '../postal/postal_resolver.dart';
import '../postal/postal_route_context.dart';
import 'real_label_probe_session.dart';

/// Corrections the rider already confirmed for a label printed without its
/// street, kept on the device only, keyed by postcode and printed text.
class StreetCorrectionMemory {
  StreetCorrectionMemory({SharedPreferencesAsync? preferences}) : _given = preferences;
  final SharedPreferencesAsync? _given;
  // Created on first use, so screens that never need it do not require storage.
  late final SharedPreferencesAsync _preferences = _given ?? SharedPreferencesAsync();
  static const _key = 'riderbiz.street_corrections.v1';
  static const _limit = 200;

  /// ADR-003: recipient addresses never outlive the workday. Entries carry
  /// the local day and anything from another day is dropped.
  static String _today(DateTime now) =>
      '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  DateTime Function() clock = DateTime.now;

  String keyFor(String cp, String printed) =>
      '${_today(clock())}|${cp.trim()}|${normalizePostalName(printed).toUpperCase().trim()}';

  Future<Map<String, String>> _read() async {
    try {
      final raw = await _preferences.getString(_key);
      final all = raw == null ? <String, String>{} : Map<String, String>.from(jsonDecode(raw) as Map);
      final today = '${_today(clock())}|';
      final kept = {for (final e in all.entries) if (e.key.startsWith(today)) e.key: e.value};
      if (kept.length != all.length) await _preferences.setString(_key, jsonEncode(kept));
      return kept;
    } catch (_) {
      return {};
    }
  }

  Future<String?> lookup(String cp, String printed) async => (await _read())[keyFor(cp, printed)];

  Future<void> remember(String cp, String printed, String corrected) async {
    final all = await _read();
    all.remove(keyFor(cp, printed));
    all[keyFor(cp, printed)] = corrected;
    while (all.length > _limit) {
      all.remove(all.keys.first);
    }
    try {
      await _preferences.setString(_key, jsonEncode(all));
    } catch (_) {
      // A lost suggestion never blocks the reading.
    }
  }
}

/// The label was printed without a routable street. Like the «dirección no
/// encontrada» notice, it proposes concrete corrections, each confirmed with
/// one tap; typing is the alternative. Without a reliable proposal the field
/// opens directly with the keyboard.
class StreetFixDialog extends StatefulWidget {
  const StreetFixDialog({required this.capture, required this.catalog, required this.route,
      this.proposals = const [], super.key});
  final RealLabelProbeSnapshot capture;
  final PostalCatalog catalog;
  final PostalRouteContext route;
  /// Most likely first: a correction already confirmed for this label, then
  /// map matches inside the read postcode.
  final List<String> proposals;

  @override
  State<StreetFixDialog> createState() => _StreetFixDialogState();
}

class _StreetFixDialogState extends State<StreetFixDialog> {
  late final String _printed = widget.capture.draft.fields['DIRECCION']?.trim() ?? '';
  late final String _unit = _keptUnit();
  late final _field = TextEditingController(text: _unit.isEmpty ? '' : ' $_unit')
    ..selection = const TextSelection.collapsed(offset: 0);
  late bool _typing = widget.proposals.isEmpty;
  String? _error;

  // Only the floor/door is kept. When the printed street has a name and a
  // portal (a street the map does not know), the wrong street is never
  // written back: the rider picks the street and the portal.
  String _keptUnit() {
    final p = addressPattern(_printed);
    if (p.portal.isNotEmpty) return p.floor;
    return printedUnit(_printed, widget.capture.draft.fields['LOCALIDAD'] ?? '');
  }

  String _title(String street) => street.toLowerCase().split(' ').map((w) => w.isEmpty ? w
      : const {'de', 'del', 'la', 'las', 'los', 'el', 'y'}.contains(w) ? w : w[0].toUpperCase() + w.substring(1)).join(' ');

  late final List<String> _streets = {
    for (final place in widget.catalog.lookup('ES', widget.capture.draft.fields['CP'] ?? ''))
      ...place.streetNames,
  }.map(_title).toList()..sort();

  String get _typed => _field.text.substring(0, _field.selection.baseOffset.clamp(0, _field.text.length)).trim();

  /// Autocomplete only after 2 typed letters; never a list of the whole postcode.
  List<String> get _suggestions {
    final typed = normalizePostalName(_typed).toUpperCase();
    if (typed.length < 2) return const [];
    int rank(String s) {
      final name = normalizePostalName(s).toUpperCase();
      return name.split(' ').any((w) => w.startsWith(typed)) ? 0 : name.contains(typed) ? 1 : 2;
    }
    final found = _streets.where((s) => rank(s) < 2).toList()..sort((a, b) => rank(a).compareTo(rank(b)));
    return found.take(4).toList();
  }

  /// One tap writes the street and leaves the cursor where the portal goes,
  /// before the floor/door that was printed.
  void _pick(String street) {
    // Keep only what the rider left after the cursor (the floor/door they
    // did not delete). Text the rider deleted is never written back.
    final cursor = _field.selection.baseOffset.clamp(0, _field.text.length);
    final rest = _field.text.substring(cursor).trim();
    final text = rest.isEmpty ? '$street ' : '$street  $rest';
    setState(() {
      _field.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: street.length + 1));
      _error = null;
    });
  }

  void _confirm(String street) {
    try {
      Navigator.of(context).pop(widget.capture.complete(
          {'DIRECCION': street.trim().replaceAll(RegExp(r'\s+'), ' ')}, widget.catalog, widget.route));
    } on FormatException catch (error) {
      setState(() {
        _typing = true;
        _error = error.message == RealLabelProbeSnapshot.streetMessage ? 'Falta el número de portal.' : error.message;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    // Suggestions follow the text before the cursor, however it changes.
    _field.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _field.removeListener(_refresh);
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    const compact = Size(112, 48);
    return AlertDialog(
      key: const Key('street-fix'),
      title: const Text('Corrige dirección'),
      scrollable: true,
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Etiqueta: «$_printed»', style: muted, maxLines: 1, overflow: TextOverflow.ellipsis),
        for (final (i, proposal) in widget.proposals.indexed)
          Padding(padding: const EdgeInsets.only(top: 10), child: DecoratedBox(
            decoration: BoxDecoration(border: Border.all(color: theme.colorScheme.outlineVariant),
                borderRadius: BorderRadius.circular(14)),
            child: Padding(padding: const EdgeInsets.fromLTRB(12, 6, 6, 6), child: Row(children: [
              Expanded(child: Text(proposal, style: theme.textTheme.titleMedium)),
              const SizedBox(width: 8),
              // The most likely correction is the single dominant action.
              i == 0
                  ? FilledButton(key: Key('street-fix-proposal-$i'), style: FilledButton.styleFrom(minimumSize: compact),
                      onPressed: () => _confirm(proposal), child: const Text('Confirmar'))
                  : OutlinedButton(key: Key('street-fix-proposal-$i'), style: OutlinedButton.styleFrom(minimumSize: compact),
                      onPressed: () => _confirm(proposal), child: const Text('Confirmar')),
            ])))),
        if (_typing) ...[
          const SizedBox(height: 12),
          TextField(
            key: const Key('street-fix-field'),
            controller: _field,
            autofocus: true,
            textInputAction: TextInputAction.done,
            keyboardType: TextInputType.streetAddress,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(hintText: 'Calle y portal', errorText: _error),
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: _confirm,
          ),
          if (_suggestions.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 6, runSpacing: 6,
            children: [for (final s in _suggestions) ActionChip(label: Text(s), onPressed: () => _pick(s))])),
        ],
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Volver al escáner')),
        if (_typing)
          FilledButton(key: const Key('street-fix-confirm'), onPressed: () => _confirm(_field.text),
              child: const Text('Confirmar'))
        else
          OutlinedButton(key: const Key('street-fix-manual'), onPressed: () => setState(() => _typing = true),
              child: const Text('Corregir a mano')),
      ],
    );
  }
}
