import 'package:flutter/material.dart';

import 'postal_resolver.dart';
import 'postal_route_context.dart';

class PostalRouteEditor extends StatefulWidget {
  const PostalRouteEditor({
    super.key,
    required this.catalog,
    required this.initial,
    this.persist,
    this.returnSelection = true,
  });
  final PostalCatalog catalog;
  final PostalRouteContext initial;
  final Future<void> Function(PostalRouteContext)? persist;
  final bool returnSelection;
  @override
  State<PostalRouteEditor> createState() => _PostalRouteEditorState();
}

class _PostalRouteEditorState extends State<PostalRouteEditor> {
  final _search = TextEditingController();
  bool _saving = false;
  String? _saveError;
  late final Set<String> _selected = {...widget.initial.placeIds};
  late final List<PostalPlace> _places =
      (<String, PostalPlace>{for (final p in widget.catalog.places) p.id: p}
          .values
          .toList()
        ..sort(
          (a, b) => '${a.locality} ${a.municipality}'.compareTo(
            '${b.locality} ${b.municipality}',
          ),
        ));
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final chosen = PostalRouteContext(countryCode: 'ES', placeIds: _selected);
    setState(() {
      _saving = true;
      _saveError = null;
    });
    var closed = false;
    try {
      chosen.validate(widget.catalog);
      await widget.persist?.call(chosen);
      if (!mounted) return;
      Navigator.of(context).pop(widget.returnSelection ? chosen : null);
      closed = true;
    } catch (_) {
      if (mounted) {
        setState(
          () => _saveError = 'No se pudo guardar. La selección anterior sigue activa. Puedes reintentar.',
        );
      }
    } finally {
      if (mounted && !closed) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = normalizePostalName(_search.text);
    final visible = _places
        .where(
          (p) =>
              query.isEmpty ||
              normalizePostalName(
                '${p.locality} ${p.municipality} ${p.aliases.join(' ')}',
              ).contains(query),
        )
        .toList();
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Localidades del recorrido')),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  widget.persist == null
                      ? 'Selecciona las localidades que atenderás. Sin selección se consulta todo el catálogo de Navarra. Los cambios se aplican a esta sesión.'
                      : 'Selecciona las localidades que atenderás. Se guardan en este dispositivo y se usan en las siguientes lecturas. Sin selección se consulta toda la referencia de Navarra.',
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _search,
                  enabled: !_saving,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Buscar localidad o municipio',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              Row(
                children: [
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      '${_selected.length} referencias seleccionadas',
                    ),
                  ),
                  TextButton(
                    onPressed: _saving ? null : () => setState(_selected.clear),
                    child: const Text('Todas las localidades'),
                  ),
                ],
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final p = visible[index];
                    return CheckboxListTile(
                      value: _selected.contains(p.id),
                      title: Text(p.locality),
                      subtitle: Text(
                        'Municipio de referencia: ${p.municipality}',
                      ),
                      onChanged: _saving
                          ? null
                          : (selected) => setState(() {
                              if (selected == true) {
                                _selected.add(p.id);
                              } else {
                                _selected.remove(p.id);
                              }
                            }),
                    );
                  },
                ),
              ),
              if (_saveError != null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _saveError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(
                      _saving
                          ? 'Guardando…'
                          : widget.persist == null
                          ? 'Aplicar a esta prueba'
                          : 'Guardar localidades',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
