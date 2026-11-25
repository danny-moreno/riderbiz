import 'package:riderbiz_mobile/theme/riderbiz_gradient_surfaces.dart';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import '../../theme/riderbiz_action_spacing.dart';
import 'package:flutter/gestures.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../operator_identification/operator_evidence.dart';
import '../operator_identification/visual_logo_detector.dart';
import 'label_model.dart';
import 'label_model_engine.dart';

class LabelModelsHost extends StatefulWidget {
  const LabelModelsHost({super.key, required this.builder});
  final Widget Function(
    List<LearnedLabelModel>,
    Future<void> Function(List<LearnedLabelModel>),
  )
  builder;
  @override
  State<LabelModelsHost> createState() => _LabelModelsHostState();
}

class _LabelModelsHostState extends State<LabelModelsHost> {
  late final LabelModelStore _store;
  late Future<List<LearnedLabelModel>> _loading;
  Future<void> _persist(List<LearnedLabelModel> models) async {
    await _store.save(models);
    if (mounted) {
      final next = Future<List<LearnedLabelModel>>.value(
        List.unmodifiable(models),
      );
      setState(() {
        _loading = next;
      });
    }
  }

  void _reloadModels() {
    final next = _store.load();
    setState(() {
      _loading = next;
    });
  }

  @override
  void initState() {
    super.initState();
    final prefs = SharedPreferencesAsync();
    _store = LabelModelStore(
      read: () => prefs.getString(LabelModelStore.key),
      write: (value) => prefs.setString(LabelModelStore.key, value),
    );
    _loading = _store.load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<LearnedLabelModel>>(
    future: _loading,
    builder: (context, snapshot) {
      if (snapshot.hasData) return widget.builder(snapshot.data!, _persist);
      return Scaffold(
        body: Center(
          child: snapshot.hasError
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'No se pudieron recuperar los modelos de etiqueta guardados.',
                    ),
                    TextButton(
                      onPressed: _reloadModels,
                      child: const Text('Reintentar'),
                    ),
                  ],
                )
              : const CircularProgressIndicator(),
        ),
      );
    },
  );
}

class LabelModelsScreen extends StatefulWidget {
  const LabelModelsScreen({
    super.key,
    required this.models,
    required this.persist,
    this.sample,
  });
  final List<LearnedLabelModel> models;
  final Future<void> Function(List<LearnedLabelModel>) persist;
  final LogoLumaImage? sample;
  @override
  State<LabelModelsScreen> createState() => _LabelModelsScreenState();
}

class _LabelModelsScreenState extends State<LabelModelsScreen> {
  late List<LearnedLabelModel> _models = [...widget.models];
  bool _busy = false;
  String? _error;
  Future<void> _save(List<LearnedLabelModel> next) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.persist(next);
      if (mounted) setState(() => _models = next);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo guardar el cambio. Los modelos anteriores se conservan.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _teach() async {
    final sample = widget.sample;
    if (sample == null || _busy) return;
    final model = await Navigator.of(context).push<LearnedLabelModel>(
      MaterialPageRoute(
        builder: (_) => TeachLabelScreen(
          sample: sample,
          persist: (model) async {
            final next = [..._models, model];
            await widget.persist(next);
            if (mounted) setState(() => _models = next);
          },
        ),
      ),
    );
    if (model != null && mounted) setState(() => _error = null);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context),
        title: const Text('Modelos de etiqueta'),
        leading: BackButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(_models),
        ),
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Incluido: DHL Parcel Connect con bloque esquinado. Puedes enseñar otros diseños; los modelos propios se guardan en este dispositivo.',
            ),
          ),
          if (_error != null)
            Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
          Expanded(
            child: ListView(
              children: [
                for (final model in _models)
                  ListTile(
                    title: Text(model.name),
                    subtitle: Text(
                      visibleOperatorBrands
                          .firstWhere((b) => b.id == model.brandId)
                          .name,
                    ),
                    trailing: IconButton(
                      tooltip: 'Eliminar modelo',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: _busy
                          ? null
                          : () => _save(
                              _models.where((m) => m.id != model.id).toList(),
                            ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: _busy || widget.sample == null || _models.length >= 16
                  ? null
                  : _teach,
              icon: const Icon(Icons.add),
              label: const Text('Enseñar con esta captura'),
            ),
          ),
          if (widget.sample == null)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Vuelve a la cámara y muestra una etiqueta completa para obtener una captura.',
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextButton(
              onPressed: _busy
                  ? null
                  : () => Navigator.of(context).pop(_models),
              child: const Text('Volver al lector'),
            ),
          ),
        ],
      ),
    ),
  );
}

class TeachLabelScreen extends StatefulWidget {
  const TeachLabelScreen({
    super.key,
    required this.sample,
    required this.persist,
  });
  final LogoLumaImage sample;
  final Future<void> Function(LearnedLabelModel) persist;
  @override
  State<TeachLabelScreen> createState() => _TeachLabelScreenState();
}

class _TeachLabelScreenState extends State<TeachLabelScreen> {
  final _name = TextEditingController(text: 'Modelo 1');
  bool _saving = false, _zoom = false, _dragging = false;
  final _view = TransformationController();
  Size? _viewport;
  String _brand = 'amazon', _zone = 'label';
  LabelRegion? _label;
  final _regions = <String, LabelRegion>{};
  Offset? _start, _end;
  ui.Image? _image;
  String? _error;
  static const zones = {
    'label': '1 · Borde de la etiqueta',
    'recipient': '2 · Destinatario',
    'street': '3 · Calle y número',
    'destination': '4 · CP y localidad',
    'ignore': 'Opcional · Excluir zona variable',
  };
  @override
  void initState() {
    super.initState();
    final s = widget.sample, rgba = Uint8List(widget.sample.bytes.length * 4);
    for (var i = 0; i < s.bytes.length; i++) {
      rgba[i * 4] = s.bytes[i];
      rgba[i * 4 + 1] = s.bytes[i];
      rgba[i * 4 + 2] = s.bytes[i];
      rgba[i * 4 + 3] = 255;
    }
    ui.decodeImageFromPixels(rgba, s.width, s.height, ui.PixelFormat.rgba8888, (
      image,
    ) {
      rgba.fillRange(0, rgba.length, 0);
      if (mounted) {
        setState(() => _image = image);
      } else {
        image.dispose();
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _view.dispose();
    _image?.dispose();
    super.dispose();
  }

  void _finishDrag(Size size) {
    final a = _start, b = _end;
    if (a == null || b == null) return;
    final rect = Rect.fromPoints(a, b).intersect(Offset.zero & size);
    var region = LabelRegion(
      rect.left / size.width,
      rect.top / size.height,
      rect.width / size.width,
      rect.height / size.height,
    );
    if (!region.valid) {
      setState(() {
        _start = null;
        _end = null;
      });
      return;
    }
    setState(() {
      _error = null;
      _start = null;
      _end = null;
      if (_zone == 'label') {
        _label = region;
        _regions.clear();
        _zone = 'recipient';
      } else {
        final label = _label;
        if (label == null) {
          _error = 'Primero marca el borde de la etiqueta.';
          return;
        }
        region = LabelRegion(
          (region.x - label.x) / label.width,
          (region.y - label.y) / label.height,
          region.width / label.width,
          region.height / label.height,
        );
        if (!region.valid) {
          _error = 'Marca esa zona dentro de la etiqueta.';
          return;
        }
        if (_zone == 'ignore') {
          final n =
              _regions.keys.where((k) => k.startsWith('ignore_')).length + 1;
          if (n > 8) {
            _error = 'Máximo ocho zonas excluidas. Vuelve a marcar el borde para reiniciar.';
            return;
          }
          _regions['ignore_$n'] = region;
        } else {
          _regions[_zone] = region;
        }
        if (_zone == 'recipient') {
          _zone = 'street';
        } else if (_zone == 'street') {
          _zone = 'destination';
        }
      }
      _start = null;
      _end = null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    var closed = false;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final label = _label;
      if (label == null ||
          !_regions.keys.toSet().containsAll({
            'recipient',
            'street',
            'destination',
          })) {
        throw const FormatException();
      }
      final privacy = LabelRegion.union(
        _regions.entries
            .where((e) => LearnedLabelModel.deliveryFields.contains(e.key))
            .map((e) => e.value),
      );
      final signature = LabelModelEngine.signature(
        widget.sample,
        label,
        privacy,
        ignored: _regions.entries
            .where((e) => e.key.startsWith('ignore_'))
            .map((e) => e.value)
            .toList(),
      );
      final model = LearnedLabelModel(
        id: 'lt_${DateTime.now().microsecondsSinceEpoch}',
        name: _name.text.trim(),
        brandId: _brand,
        aspect:
            label.width *
            widget.sample.width /
            (label.height * widget.sample.height),
        regions: _regions,
        signature: signature,
      );
      await widget.persist(model);
      if (mounted) {
        Navigator.of(context).pop(model);
        closed = true;
      }
    } on FormatException {
      if (mounted) {
        setState(
          () => _error = 'Marca el borde y las tres zonas de texto, dejando visible parte del diseño fijo. Usa una captura frontal y nítida.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo guardar. Tus zonas se conservan; vuelve a intentarlo.',
        );
      }
    } finally {
      if (mounted && !closed) setState(() => _saving = false);
    }
  }

  Future<void> _details() async {
    if (_saving) return;
    var name = _name.text, brand = _brand;
    final chosen = await showRiderBizGradientBottomSheet<(String, String)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Datos del modelo',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              TextFormField(
                initialValue: name,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Nombre del modelo',
                ),
                onChanged: (value) => name = value,
              ),
              DropdownButtonFormField<String>(
                initialValue: brand,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Operador o marca asociada',
                ),
                items: [
                  for (final b in visibleOperatorBrands)
                    DropdownMenuItem(
                      value: b.id,
                      child: Text(
                        '${b.name}${b.commerce ? ' · marca comercial' : ''}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => update(() => brand = value!),
              ),
              const SizedBox(height: 16),
              const Text(
                'Marca el borde y las tres zonas de texto. Puedes arrastrar o tocar dos esquinas. Para ampliar usa +, o cambia a Mover y pellizca la imagen. Vuelve a Marcar para seleccionar sobre la imagen ampliada.',
              ),
              const SizedBox(height: 8),
              const Text(
                'Excluye códigos, remitente y otros datos variables. Volver a dibujar el borde reinicia las zonas.',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pop((name, brand)),
                child: const Text('Listo'),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && chosen != null) {
      setState(() {
        _name.text = chosen.$1;
        _brand = chosen.$2;
      });
    }
  }

  void _scale(double factor) {
    final size = _viewport;
    if (size == null || _saving) return;
    final current = _view.value, before = current.getMaxScaleOnAxis();
    final next = (before * factor).clamp(1.0, 8.0), ratio = next / before;
    if (next == 1) {
      _view.value = Matrix4.identity();
      return;
    }
    final cx = size.width / 2, cy = size.height / 2;
    _view.value = Matrix4.identity()
      ..setEntry(0, 0, next)
      ..setEntry(1, 1, next)
      ..setEntry(0, 3, cx - (cx - current.entry(0, 3)) * ratio)
      ..setEntry(1, 3, cy - (cy - current.entry(1, 3)) * ratio);
    setState(() {
      _start = null;
      _end = null;
    });
  }

  void _corner(Offset point, Size size) {
    if (_start == null) {
      setState(() {
        _start = point;
        _end = point;
      });
    } else {
      _end = point;
      _finishDrag(size);
    }
  }

  Widget _canvas() => LayoutBuilder(
    builder: (context, constraints) {
      final viewport = constraints.biggest;
      if (_viewport != viewport) {
        _viewport = viewport;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _view.value = Matrix4.identity();
        });
      }
      final aspect = widget.sample.width / widget.sample.height;
      final width = (viewport.width / aspect <= viewport.height)
          ? viewport.width
          : viewport.height * aspect;
      final size = Size(width, width / aspect);
      return Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              key: const ValueKey('label-model-viewport'),
              transformationController: _view,
              panEnabled: _zoom && !_saving,
              scaleEnabled: _zoom && !_saving,
              minScale: 1,
              maxScale: 8,
              boundaryMargin: const EdgeInsets.all(160),
              child: SizedBox(
                width: viewport.width,
                height: viewport.height,
                child: Center(
                  child: SizedBox(
                    width: size.width,
                    height: size.height,
                    child: GestureDetector(
                      key: const ValueKey('label-model-canvas'),
                      behavior: HitTestBehavior.opaque,
                      dragStartBehavior: DragStartBehavior.down,
                      onTapUp: _zoom || _saving
                          ? null
                          : (d) => _corner(d.localPosition, size),
                      onPanStart: _zoom || _saving
                          ? null
                          : (d) => setState(() {
                              _dragging = true;
                              _start = d.localPosition;
                              _end = d.localPosition;
                            }),
                      onPanUpdate: _zoom || _saving
                          ? null
                          : (d) => setState(() => _end = d.localPosition),
                      onPanEnd: _zoom || _saving
                          ? null
                          : (_) {
                              _dragging = false;
                              _finishDrag(size);
                            },
                      onPanCancel: () {
                        if (_dragging) {
                          setState(() {
                            _dragging = false;
                            _start = null;
                            _end = null;
                          });
                        }
                      },
                      child: CustomPaint(
                        foregroundPainter: _ZonesPainter(
                          _label,
                          _regions,
                          _start,
                          _end,
                          _view,
                        ),
                        child: RawImage(
                          image: _image,
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Material(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Ampliar',
                    onPressed: _saving ? null : () => _scale(1.5),
                    icon: const Icon(Icons.add, color: Colors.white),
                  ),
                  IconButton(
                    tooltip: 'Reducir',
                    onPressed: _saving ? null : () => _scale(1 / 1.5),
                    icon: const Icon(Icons.remove, color: Colors.white),
                  ),
                  IconButton(
                    tooltip: 'Ver etiqueta completa',
                    onPressed: _saving
                        ? null
                        : () {
                            _view.value = Matrix4.identity();
                            setState(() {
                              _start = null;
                              _end = null;
                            });
                          },
                    icon: const Icon(Icons.fit_screen, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Enseñar etiqueta', style: TextStyle(fontSize: 18)),
            Text(
              '${visibleOperatorBrands.firstWhere((b) => b.id == _brand).name} · ${_name.text}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Operador y nombre',
            onPressed: _saving ? null : _details,
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: SafeArea(
        bottom: RiderBizActionSpacing.safeAreaBottom(context),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: DropdownButton<String>(
                value: _zone,
                isExpanded: true,
                items: [
                  for (final e in zones.entries)
                    DropdownMenuItem(
                      value: e.key,
                      child: Text(
                        e.value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() {
                        _zone = value!;
                        _start = null;
                        _end = null;
                      }),
              ),
            ),
            Expanded(
              child: ColoredBox(color: Colors.black, child: _canvas()),
            ),
            if (_error != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 72),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(8, 6, 8, RiderBizActionSpacing.bottom(context, fallback: 6)),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                            _zoom = !_zoom;
                            _start = null;
                            _end = null;
                          }),
                    icon: Icon(_zoom ? Icons.open_with : Icons.edit_outlined),
                    label: Text(_zoom ? 'Mover' : 'Marcar'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Guardando…' : 'Guardar modelo'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ZonesPainter extends CustomPainter {
  _ZonesPainter(this.label, this.regions, this.start, this.end, this.view)
    : super(repaint: view);
  final TransformationController view;
  final LabelRegion? label;
  final Map<String, LabelRegion> regions;
  final Offset? start, end;
  @override
  void paint(Canvas canvas, Size size) {
    final scale = view.value.getMaxScaleOnAxis();
    void draw(LabelRegion r, Color color) {
      canvas.drawRect(
        Rect.fromLTWH(
          r.x * size.width,
          r.y * size.height,
          r.width * size.width,
          r.height * size.height,
        ),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 / scale,
      );
    }

    if (label != null) {
      draw(label!, Colors.yellow);
      for (final e in regions.entries) {
        draw(e.value.inside(label!), switch (e.key) {
          'recipient' => Colors.cyan,
          'street' => Colors.greenAccent,
          _ => Colors.orange,
        });
      }
    }
    if (start != null && start == end) {
      canvas.drawCircle(
        start!,
        5 / scale,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 / scale,
      );
    }
    if (start != null && end != null) {
      canvas.drawRect(
        Rect.fromPoints(start!, end!),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 / scale,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ZonesPainter old) => true;
}
