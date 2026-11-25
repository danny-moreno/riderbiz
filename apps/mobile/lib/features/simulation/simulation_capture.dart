import 'package:flutter/material.dart';

import '../../theme/riderbiz_gradient_surfaces.dart';

import '../label_ocr/label_capture_layout.dart';
import '../workspace/workspace_store.dart';
import 'simulation_scenario.dart';

class SimulationCapture extends StatefulWidget {
  const SimulationCapture({
    required this.store,
    required this.onFinished,
    this.pickup = false,
    super.key,
  });
  final WorkspaceStore store;
  final VoidCallback onFinished;
  final bool pickup;
  @override
  State<SimulationCapture> createState() => _SimulationCaptureState();
}

class _SimulationCaptureState extends State<SimulationCapture> {
  int _index = 0, _event = 0;
  String? _reference;
  bool _repeated = false, _saving = false;
  String? _error;
  Map<String, dynamic>? _lastJob;

  late final _packages = SimulationScenario.workload()
      .where((job) => job['kind'] == (widget.pickup ? 'pickup' : 'delivery'))
      .toList();
  @override
  void initState() {
    super.initState();
    final read = widget.store.setup['simulationReadIds'] as List? ?? [];
    final next = _packages.indexWhere((job) => !read.contains(job['id']));
    _index = next < 0 ? 0 : next;
  }

  Future<void> _read({bool repeat = false}) async {
    if (_saving) return;
    final job = repeat && _lastJob != null
        ? _lastJob!
        : _packages[_index % _packages.length];
    var duplicate = false;
    setState(() => _saving = true);
    try {
      await widget.store.updateSimulationSetup((configuration) {
        final ids = List<int>.from(
          configuration['simulationReadIds'] as List? ?? [],
        );
        duplicate = ids.contains(job['id']);
        return {
          ...configuration,
          'simulationReadIds': duplicate ? ids : [...ids, job['id']],
        };
      });
      if (!mounted) return;
      setState(() {
        _repeated = duplicate;
        _lastJob = job;
        _reference = 'SIM-READ-${job['id']}-${++_event}';
        _error = null;
        if (!repeat) _index = (_index + 1) % _packages.length;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo guardar la lectura de prueba. Reintenta.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = _packages[_index % _packages.length];
    return LabelCaptureLayout(
      preview: ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 100, 12, 220),
          child: SingleChildScrollView(
            child: RiderBizGradientCard(
              margin: const EdgeInsets.all(8),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('ETIQUETA SINTÉTICA · SIN CÁMARA'),
                    const Text(
                      'Carga de 50 paquetes precargada. Ensaya sus lecturas y duplicados.',
                      style: TextStyle(fontSize: 11),
                    ),
                    const SizedBox(height: 12),
                    Text('Paquete #${job['id']} · ${job['carrierName']}'),
                    Text(
                      '${job['address']}\n${job['cp']}\nEspaña',
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _saving ? null : () => _read(),
                      child: const Text('Simular lectura'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _saving || _reference == null
                          ? null
                          : () => _read(repeat: true),
                      child: const Text('Repetir último paquete'),
                    ),
                    if (_error != null) Text(_error!),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      count: (widget.store.setup['simulationReadIds'] as List? ?? []).length,
      reference: _reference,
      operatorName: _lastJob?['carrierName'] as String?,
      zoneIdentifier: _lastJob?['zone'] as String?,
      zoneIsSynthetic: true,
      repeated: _repeated,
      onFinish: widget.onFinished,
    );
  }
}
