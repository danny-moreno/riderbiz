import '../../theme/riderbiz_more_menu.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import '../../theme/riderbiz_action_spacing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'workspace_components.dart';
import 'workspace_store.dart';
export 'expense_editor.dart';

class ProfileEditor extends StatefulWidget {
  const ProfileEditor({required this.store, super.key});
  final WorkspaceStore store;
  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  late final _name = TextEditingController(text: widget.store.name);
  late String? _photo = widget.store.photoPath;
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _recoverPhoto();
  }

  Future<void> _recoverPhoto() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final lost = await ImagePicker().retrieveLostData();
      if (lost.files?.isNotEmpty == true) {
        await _validatePhoto(lost.files!.first);
      }
    } catch (_) {
      /* No pending picker result or platform unavailable. */
    }
  }

  Future<void> _validatePhoto(XFile file) async {
    if (await file.length() > 5 * 1024 * 1024) {
      throw const FormatException('Elige una imagen de hasta 5 MB.');
    }
    final codec = await ui.instantiateImageCodec(await file.readAsBytes());
    codec.dispose();
    if (mounted) setState(() => _photo = file.path);
  }

  Future<void> _choose() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 90,
      );
      if (file != null) await _validatePhoto(file);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo abrir la foto. Elige una imagen de hasta 5 MB.',
        );
      }
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Indica tu nombre de pila.');
      return;
    }
    setState(() => _busy = true);
    try {
      String? saved = _photo;
      if (saved != null && saved != widget.store.photoPath) {
        final folder = await getApplicationSupportDirectory();
        final target = File(
          '${folder.path}/profile_${DateTime.now().microsecondsSinceEpoch}.img',
        );
        saved = (await File(saved).copy(target.path)).path;
      }
      await widget.store.saveProfile(_name.text, saved);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo guardar el perfil. Reintenta sin cerrar la pantalla.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context), actions: [const RiderBizMoreMenu()], title: const Text('Personalizar perfil')),
    body: ListView(
      padding: EdgeInsets.fromLTRB(22, 22, 22, RiderBizActionSpacing.bottom(context, fallback: 22)),
      children: spaceWorkChildren([
        Center(child: WorkAvatar(path: _photo)),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _busy ? null : _choose,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: const Text('Elegir foto'),
        ),
        if (_photo != null)
          TextButton(
            onPressed: _busy ? null : () => setState(() => _photo = null),
            child: const Text('Quitar foto'),
          ),
        const SizedBox(height: 20),
        WorkPanel(
          accent: rbAqua,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('profile-given-name'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.givenName],
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Nombre de pila',
                  hintText: 'Tu nombre',
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  helperText: 'Así aparecerás en RiderBiz.',
                  helperMaxLines: 2,
                ),
              ),
              workNote(
                'Tu foto es opcional y se guarda en este dispositivo. Tu nombre visible no cambia los datos fiscales.',
              ),
            ],
          ),
        ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Guardando…' : 'Guardar perfil'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar cambios'),
        ),
      ]),
    ),
  );
}

class DashboardEditor extends StatefulWidget {
  const DashboardEditor({required this.store, super.key});
  final WorkspaceStore store;
  @override
  State<DashboardEditor> createState() => _DashboardEditorState();
}

class _DashboardEditorState extends State<DashboardEditor> {
  late List<String> _modules = List.of(widget.store.modules);
  late List<String> _shortcuts = List.of(widget.store.shortcuts);
  String? _error;
  bool _busy = false;
  Future<void> _save() async {
    if (!WorkspaceStore.validLayout(_modules, _shortcuts)) {
      setState(
        () => _error = 'Mantén al menos un módulo y, si muestras accesos rápidos, al menos un acceso. Evita duplicados.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.store.saveLayout(_modules, _shortcuts);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo guardar la distribución.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context), actions: [const RiderBizMoreMenu()], title: const Text('Personalizar Dashboard')),
    body: ListView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, RiderBizActionSpacing.bottom(context, fallback: 20)),
      children: spaceWorkChildren([
        const WorkPanel(
          child: Text(
            'Perfil → Inicio de jornada\nEsta zona permanece siempre arriba. Los módulos se ordenan debajo.',
          ),
        ),
        for (final id in [
          ..._modules,
          ...moduleLabels.keys.where((id) => !_modules.contains(id)),
        ])
          WorkPanel(
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(moduleLabels[id]!),
                  value: _modules.contains(id),
                  onChanged: (on) => setState(
                    () => on ? _modules.add(id) : _modules.remove(id),
                  ),
                ),
                if (_modules.contains(id))
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        tooltip: 'Subir ${moduleLabels[id]}',
                        icon: const Icon(Icons.arrow_upward),
                        onPressed: _modules.indexOf(id) == 0
                            ? null
                            : () => setState(() {
                                final i = _modules.indexOf(id);
                                _modules.removeAt(i);
                                _modules.insert(i - 1, id);
                              }),
                      ),
                      IconButton(
                        tooltip: 'Bajar ${moduleLabels[id]}',
                        icon: const Icon(Icons.arrow_downward),
                        onPressed: _modules.indexOf(id) == _modules.length - 1
                            ? null
                            : () => setState(() {
                                final i = _modules.indexOf(id);
                                _modules.removeAt(i);
                                _modules.insert(i + 1, id);
                              }),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        workHeading('Tus accesos rápidos'),
        for (final entry in shortcutLabels.entries)
          CheckboxListTile(
            title: Text(entry.value),
            value: _shortcuts.contains(entry.key),
            onChanged: (on) => setState(() {
              if (on == true) {
                if (_shortcuts.length < 4) _shortcuts.add(entry.key);
              } else {
                _shortcuts.remove(entry.key);
              }
            }),
          ),
        workNote(
          'Hasta cuatro accesos. El orden de selección será su orden en el inicio.',
        ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text('Guardar distribución'),
        ),
        TextButton(
          onPressed: () => setState(() {
            _modules = ['quick', 'accounts', 'reports'];
            _shortcuts = ['scanner', 'deliveries', 'expense', 'vehicle'];
          }),
          child: const Text('Usar diseño por defecto'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar cambios'),
        ),
      ]),
    ),
  );
}

class SuggestionsScreen extends StatefulWidget {
  const SuggestionsScreen({required this.store, super.key});
  final WorkspaceStore store;
  @override
  State<SuggestionsScreen> createState() => _SuggestionsScreenState();
}

class _SuggestionsScreenState extends State<SuggestionsScreen> {
  final _title = TextEditingController(),
      _description = TextEditingController();
  String _category = 'Mejora de una función';
  String? _error;
  bool _busy = false;
  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _description.text.trim().isEmpty) {
      setState(() => _error = 'Completa el título y la descripción.');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.store.saveSuggestion(
        _title.text,
        _description.text,
        _category,
      );
      _title.clear();
      _description.clear();
      if (mounted) setState(() => _error = null);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo guardar la propuesta.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context), actions: [const RiderBizMoreMenu()], title: const Text('¿Cómo podemos mejorar?')),
    body: ListView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, RiderBizActionSpacing.bottom(context, fallback: 20)),
      children: spaceWorkChildren([
        workHeading('Cuéntanos qué echas en falta en RiderBiz.'),
        TextField(
          controller: _title,
          maxLength: 100,
          decoration: const InputDecoration(labelText: 'Título'),
        ),
        DropdownButtonFormField<String>(
          initialValue: _category,
          isExpanded: true,
          items: [
            'Mejora de una función',
            'Nueva función',
            'Problema de uso',
            'Otra sugerencia',
          ].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
          onChanged: (v) => setState(() => _category = v!),
        ),
        TextField(
          controller: _description,
          maxLength: 2000,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: '¿Qué cambiarías y cómo te ayudaría?',
          ),
        ),
        workNote(
          'Evita datos de destinatarios. Se guarda como borrador local; el envío a RiderBiz aún no está conectado.',
        ),
        if (_error != null) Text(_error!),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text('Guardar propuesta'),
        ),
        const SizedBox(height: 20),
        workHeading('Mis propuestas'),
        for (final item in widget.store.suggestions)
          WorkPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item['title'] as String),
                const Text(
                  'Borrador local · sin enviar',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
      ]),
    ),
  );
}
