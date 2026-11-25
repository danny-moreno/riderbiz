import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../workspace/workspace_components.dart';

typedef TerritoryChange = FutureOr<void> Function(List<Map<String, dynamic>>);

class TerritorySelector extends StatefulWidget {
  const TerritorySelector({
    required this.selected,
    required this.onChanged,
    super.key,
  });
  final List<Map<String, dynamic>> selected;
  final TerritoryChange onChanged;
  @override
  State<TerritorySelector> createState() => _TerritorySelectorState();
}

class _TerritorySelectorState extends State<TerritorySelector> {
  Map<String, dynamic>? _catalog;
  String? _province, _loadError, _saveError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final data = jsonDecode(
        await rootBundle.loadString('assets/data/territory.json'),
      ) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _catalog = data;
        final id = widget.selected.map(_cityId).whereType<String>().firstOrNull;
        _province ??= id?.substring(0, 2);
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _loadError = 'No se pudo abrir el catálogo territorial.',
        );
      }
    }
  }

  List<List<dynamic>> _rows(String key) => ((_catalog?[key] as List?) ?? [])
      .map((e) => List<dynamic>.from(e as List))
      .toList();
  String? _cityId(Map<String, dynamic> area) {
    final explicit = area['municipalityId']?.toString();
    if (explicit != null && RegExp(r'^\d{5}$').hasMatch(explicit)) {
      return explicit;
    }
    final id = area['id']?.toString() ?? '';
    if (id.startsWith('municipality:')) return id.substring(13);
    return RegExp(r'^\d{5}:').hasMatch(id) ? id.substring(0, 5) : null;
  }

  String _kind(Map<String, dynamic> area) =>
      area['kind'] as String? ??
      ((area['id'] as String).startsWith('municipality:')
          ? 'municipality'
          : 'neighborhood');
  List<String> _codes(Map<String, dynamic> area) =>
      List<String>.from(area['cps'] as List);
  List<Map<String, dynamic>> _cityAreas(String city) =>
      widget.selected.where((a) => _cityId(a) == city).toList();
  Set<String> get _selectedCities =>
      widget.selected.map(_cityId).whereType<String>().toSet();

  Map<String, dynamic> _municipality(List<dynamic> row) => {
    'id': 'municipality:${row[0]}',
    'name': row[1],
    'kind': 'municipality',
    'cps': List<String>.from(row[2] as List),
  };
  List<Map<String, dynamic>> _districts(String city) {
    final names = Map<String, dynamic>.from(
      (_catalog?['districtNames'] as Map? ?? {})[city] as Map? ?? {},
    );
    final result = <String, Map<String, dynamic>>{};
    for (final r in _rows('municipalDistricts').where((r) => r[0] == city)) {
      result[r[1] as String] = {
        'id': r[1],
        'name': r[2],
        'kind': 'district',
        'cps': List<String>.from(r[3] as List),
      };
    }
    for (final r in _rows(
      'districts',
    ).where((r) => r[0] == city && names.containsKey(r[1]))) {
      final id = '$city:named-district:${r[1]}';
      result[id] = {
        'id': id,
        'name': names[r[1]],
        'kind': 'district',
        'cps': List<String>.from(r[2] as List),
      };
    }
    return result.values.where((a) => _codes(a).isNotEmpty).toList();
  }

  List<Map<String, dynamic>> _neighborhoods(String city) => [
    for (final r in _rows('neighborhoods').where((r) => r[0] == city))
      {
        'id': r[1],
        'name': r[2],
        'kind': 'neighborhood',
        'cps': List<String>.from(r[3] as List),
      },
  ].where((a) => _codes(a).isNotEmpty).toList();
  Map<String, dynamic> _makeArea(
    Map<String, dynamic> choice,
    List<dynamic> municipality, [
    Map<String, dynamic>? previous,
  ]) => {
    ...?previous,
    ...choice,
    'cps': previous == null ? _codes(choice) : _codes(previous),
    'municipalityId': municipality[0],
    'municipality': municipality[1],
    'province': (municipality[0] as String).substring(0, 2),
    'country': 'ES',
    'relationStatus': previous?['relationStatus'] ?? 'pending',
    'automaticAssignmentAllowed': false,
  };

  Future<void> _commit(List<Map<String, dynamic>> next) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await widget.onChanged(next);
    } catch (_) {
      if (mounted) {
        setState(
          () => _saveError = 'No se pudo guardar la selección. Reintenta.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _replaceCity(String city, List<Map<String, dynamic>> next) =>
      _commit([...widget.selected.where((a) => _cityId(a) != city), ...next]);

  Future<void> _setCities(
    List<List<dynamic>> municipalities,
    Set<String> ids,
  ) async {
    final picked = ids.map((s) => s.substring(13)).toSet();
    final next = widget.selected
        .where((a) => !(_cityId(a)?.startsWith(_province!) ?? false))
        .toList();
    for (final row in municipalities.where((r) => picked.contains(r[0]))) {
      final previous = _cityAreas(row[0] as String);
      next.addAll(
        previous.isNotEmpty ? previous : [_makeArea(_municipality(row), row)],
      );
    }
    await _commit(next);
  }

  Future<void> _setNamed(
    List<dynamic> municipality,
    String kind,
    List<Map<String, dynamic>> choices,
    Set<String> ids,
  ) async {
    final city = municipality[0] as String;
    final existing = _cityAreas(city);
    final next = existing
        .where((a) => _kind(a) != 'municipality' && _kind(a) != kind)
        .toList();
    for (final choice in choices.where((a) => ids.contains(a['id']))) {
      next.add(
        _makeArea(
          choice,
          municipality,
          existing.where((a) => a['id'] == choice['id']).firstOrNull,
        ),
      );
    }
    if (next.isEmpty) {
      next.add(_makeArea(_municipality(municipality), municipality));
    }
    await _replaceCity(city, next);
  }

  Widget _postalArea(
    Map<String, dynamic> selected,
    Map<String, dynamic> choice,
    String city,
  ) {
    final available = _codes(choice);
    final current = _codes(selected);
    Future<void> updateCodes(List<String> codes) => _replaceCity(city, [
      for (final area in _cityAreas(city))
        if (area['id'] == selected['id'])
          {
            ...area,
            'cps': codes,
            'relationStatus': 'pending',
            'automaticAssignmentAllowed': false,
          }
        else
          area,
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 24),
        Text(
          '${selected['name']} (${available.length} CP)',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        Text('${current.length} de ${available.length} CP seleccionados'),
        TextButton.icon(
          key: ValueKey('all-cp-${selected['id']}'),
          onPressed: _saving || current.length == available.length
              ? null
              : () => updateCodes(List.of(available)),
          icon: const Icon(Icons.select_all),
          label: const Text('Seleccionar todos los CP'),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final code in available)
              FilterChip(
                key: ValueKey('cp-${selected['id']}-$code'),
                label: Text(code),
                selected: current.contains(code),
                onSelected: _saving
                    ? null
                    : (on) {
                        if (!on && current.length == 1) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Conserva al menos un CP o quita la localidad.',
                              ),
                            ),
                          );
                          return;
                        }
                        updateCodes(
                          on
                              ? [...current, code]
                              : current.where((c) => c != code).toList(),
                        );
                      },
              ),
          ],
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Conozco la zona y confirmo esta relación postal'),
          subtitle: const Text(
            'Confirmación provisional local; no es una aprobación postal definitiva.',
          ),
          value: selected['relationStatus'] == 'local_provisional',
          onChanged: _saving
              ? null
              : (v) => _replaceCity(city, [
                  for (final area in _cityAreas(city))
                    if (area['id'] == selected['id'])
                      {
                        ...area,
                        'relationStatus': v == true
                            ? 'local_provisional'
                            : 'pending',
                        'automaticAssignmentAllowed': false,
                      }
                    else
                      area,
                ]),
        ),
      ],
    );
  }

  Widget _cityCard(List<dynamic> municipality) {
    final city = municipality[0] as String;
    final selected = _cityAreas(city);
    final districts = _districts(city), neighborhoods = _neighborhoods(city);
    final named = [...districts, ...neighborhoods];
    final hasNamed = selected.any((a) => _kind(a) != 'municipality');
    return WorkPanel(
      child: ExpansionTile(
        key: PageStorageKey('territory-city-$city'),
        initiallyExpanded: true,
        tilePadding: EdgeInsets.zero,
        title: Text(municipality[1] as String),
        subtitle: Text(
          '${selected.length} áreas · ${selected.expand(_codes).toSet().length} CP',
        ),
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: ValueKey('remove-city-$city'),
              onPressed: _saving ? null : () => _replaceCity(city, []),
              icon: const Icon(Icons.close),
              label: const Text('Quitar localidad'),
            ),
          ),
          if (districts.isNotEmpty)
            _TerritoryMultiDropdown(
              fieldId: 'districts-$city',
              label: 'Distritos',
              choices: districts,
              selected: selected
                  .where((a) => _kind(a) == 'district')
                  .map((a) => a['id'] as String)
                  .toSet(),
              disabled: _saving,
              onChanged: (ids) =>
                  _setNamed(municipality, 'district', districts, ids),
            ),
          if (neighborhoods.isNotEmpty)
            _TerritoryMultiDropdown(
              fieldId: 'neighborhoods-$city',
              label: 'Barrios',
              choices: neighborhoods,
              selected: selected
                  .where((a) => _kind(a) == 'neighborhood')
                  .map((a) => a['id'] as String)
                  .toSet(),
              disabled: _saving,
              onChanged: (ids) =>
                  _setNamed(municipality, 'neighborhood', neighborhoods, ids),
            ),
          if (!hasNamed)
            const Text(
              'Sin barrios ni distritos seleccionados: toda la localidad. Puedes limitar sus CP.',
            ),
          if (districts.isNotEmpty && neighborhoods.isNotEmpty)
            const Text(
              'Un distrito incluye sus CP completos. Para limitarte a barrios, deja los distritos sin seleccionar.',
            ),
          for (final area in selected)
            _postalArea(
              area,
              _kind(area) == 'municipality'
                  ? _municipality(municipality)
                  : named.where((a) => a['id'] == area['id']).firstOrNull ??
                        area,
              city,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loadError != null) {
      return Column(
        children: [
          Text(_loadError!),
          TextButton(onPressed: _load, child: const Text('Reintentar')),
        ],
      );
    }
    if (_catalog == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final allCities = _rows('municipalities');
    final selected = _selectedCities;
    final provinceCities = allCities
        .where((r) => (r[0] as String).startsWith(_province ?? 'NONE'))
        .toList();
    return LayoutBuilder(
      builder: (context, bounds) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            initialValue: 'ES',
            decoration: const InputDecoration(labelText: 'País'),
            items: const [DropdownMenuItem(value: 'ES', child: Text('España'))],
            onChanged: _saving ? null : (_) {},
          ),
          const SizedBox(height: 16),
          DropdownMenu<String>(
            key: ValueKey('province-$_province'),
            enabled: !_saving,
            width: bounds.maxWidth,
            label: const Text('Provincia'),
            enableFilter: true,
            requestFocusOnTap: true,
            initialSelection: _province,
            dropdownMenuEntries: _rows('provinces')
                .map(
                  (r) => DropdownMenuEntry(
                    value: r[0] as String,
                    label: r[1] as String,
                  ),
                )
                .toList(),
            onSelected: (v) => setState(() => _province = v),
          ),
          const SizedBox(height: 16),
          if (_province != null)
            _TerritoryMultiDropdown(
              key: ValueKey('municipalities-$_province'),
              fieldId: 'territory-municipalities',
              label: 'Localidades / municipios',
              choices: provinceCities
                  .where((r) => (r[2] as List).isNotEmpty)
                  .map(_municipality)
                  .toList(),
              selected: {
                for (final city in selected.where(
                  (id) => id.startsWith(_province!),
                ))
                  'municipality:$city',
              },
              disabled: _saving,
              onChanged: (ids) => _setCities(provinceCities, ids),
            ),
          const Text(
            'Puedes elegir varias localidades y varios barrios en cada una.',
          ),
          const SizedBox(height: 16),
          Text(
            'Tu selección: ${selected.length} localidades · ${widget.selected.where((a) => _kind(a) == 'neighborhood').length} barrios · ${widget.selected.where((a) => _kind(a) == 'district').length} distritos',
            key: const Key('territory-summary'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (_saving) const LinearProgressIndicator(),
          if (_saveError != null)
            Text(
              _saveError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          for (final municipality in allCities.where(
            (r) => selected.contains(r[0]),
          ))
            _cityCard(municipality),
          workNote(
            'Catálogo de referencia. La aprobación postal nacional sigue pendiente. El CP por sí solo no delimita un barrio.',
          ),
        ],
      ),
    );
  }
}

class _TerritoryMultiDropdown extends StatefulWidget {
  const _TerritoryMultiDropdown({
    super.key,
    required this.fieldId,
    required this.label,
    required this.choices,
    required this.selected,
    required this.disabled,
    required this.onChanged,
  });
  final String fieldId, label;
  final List<Map<String, dynamic>> choices;
  final Set<String> selected;
  final bool disabled;
  final Future<void> Function(Set<String>) onChanged;
  @override
  State<_TerritoryMultiDropdown> createState() =>
      _TerritoryMultiDropdownState();
}

class _TerritoryMultiDropdownState extends State<_TerritoryMultiDropdown> {
  bool _open = false;
  String _query = '';
  void _toggle() => setState(() {
    _open = !_open;
    if (!_open) _query = '';
  });
  @override
  Widget build(BuildContext context) {
    final visible = widget.choices
        .where(
          (a) => '${a['name']} ${(a['cps'] as List).join(' ')}'
              .toLowerCase()
              .contains(_query.toLowerCase()),
        )
        .toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: ValueKey(widget.fieldId),
            onTap: widget.disabled ? null : _toggle,
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: widget.label,
                enabled: !widget.disabled,
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.all(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.selected.isEmpty
                          ? 'Seleccionar'
                          : '${widget.selected.length} seleccionadas',
                    ),
                  ),
                  Icon(_open ? Icons.arrow_drop_up : Icons.arrow_drop_down),
                ],
              ),
            ),
          ),
          if (_open) ...[
            const SizedBox(height: 8),
            TextField(
              key: ValueKey('territory-search-${widget.fieldId}'),
              enabled: !widget.disabled,
              decoration: const InputDecoration(
                labelText: 'Buscar por nombre o CP',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            SizedBox(
              height: 240,
              child: ListView.builder(
                key: ValueKey('territory-options-${widget.fieldId}'),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final item = visible[index];
                  final id = item['id'] as String;
                  final codes = List<String>.from(item['cps'] as List);
                  return CheckboxListTile(
                    key: ValueKey('choose-$id'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${item['name']} (${codes.length} CP) · ${codes.join(', ')}',
                    ),
                    value: widget.selected.contains(id),
                    onChanged: widget.disabled
                        ? null
                        : (on) {
                            FocusScope.of(context).unfocus();
                            final next = Set<String>.from(widget.selected);
                            if (on == true) {
                              next.add(id);
                            } else {
                              next.remove(id);
                            }
                            widget.onChanged(next);
                          },
                  );
                },
              ),
            ),
            TextButton(
              key: ValueKey('close-${widget.fieldId}'),
              onPressed: widget.disabled ? null : _toggle,
              child: const Text('Cerrar desplegable'),
            ),
          ],
        ],
      ),
    );
  }
}
