import '../../theme/riderbiz_more_menu.dart';
import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import '../../theme/riderbiz_gradient_surfaces.dart';
import '../workspace/workspace_components.dart';
import '../workspace/workspace_store.dart';
import 'simulation_session.dart';

class SimulationControls extends StatefulWidget {
  const SimulationControls({required this.session, super.key});
  final SimulationSession session;
  @override
  State<SimulationControls> createState() => _SimulationControlsState();
}

class _SimulationControlsState extends State<SimulationControls> {
  bool _busy = false;
  String? _error;
  Future<void> _run(
    Future<void> Function() action, {
    bool close = false,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted && close) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo guardar el cambio de prueba. Reintenta.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.session.store;
    return Scaffold(
      appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context), title: const Text('Control de simulación')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: spaceWorkChildren([
          const WorkPanel(
            child: Text(
              '50 paquetes · 40 entregas · 10 recogidas · 4 zonas. Los movimientos, tarifas y gastos son ficticios. Tu progreso de prueba se conserva al salir.',
            ),
          ),
          workHeading('Perfil de prueba'),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: store.setup['role'] as String? ?? 'owner',
            items: const [
              DropdownMenuItem(
                value: 'owner',
                child: Text('Autónomo · versión completa'),
              ),
              DropdownMenuItem(
                value: 'employee',
                child: Text('Trabajador · versión básica'),
              ),
            ],
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) {
                      _run(
                        () => store.updateSimulationSetup(
                          (configuration) => {...configuration, 'role': value},
                        ),
                        close: true,
                      );
                    }
                  },
          ),
          workHeading('Motor de ruta'),
          DropdownButtonFormField<String>(
            initialValue:
                store.setup['simulationRouting'] as String? ?? 'local',
            isExpanded: true,
            items: const [
              DropdownMenuItem(
                value: 'local',
                child: Text('Ensayo local · sin servicios'),
              ),
              DropdownMenuItem(
                value: 'vroom',
                child: Text('VROOM / OSRM · datos ficticios'),
              ),
            ],
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) {
                      _run(
                        () => store.updateSimulationSetup(
                          (configuration) => {
                            ...configuration,
                            'simulationRouting': value,
                          },
                        ),
                        close: true,
                      );
                    }
                  },
          ),
          WorkPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                workHeading('Lectura y ruta de ensayo'),
                const Text(
                  'La lectura utiliza etiquetas sintéticas. El ensayo local conserva un orden de muestra y une puntos sin calcular calles o tiempos reales. La opción VROOM / OSRM usa el motor real con esta carga ficticia y requiere los servicios conectados. Las pruebas técnicas siguen aparte.',
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () => _run(
                    () => store.updateSimulationSetup(
                      (configuration) => {
                        ...configuration,
                        'completed': false,
                        'step': 0,
                      },
                    ),
                    close: true,
                  ),
            icon: const Icon(Icons.app_registration),
            label: const Text('Probar configuración inicial'),
          ),
          if (store.setup['role'] != 'employee')
            OutlinedButton.icon(
              onPressed:
                  _busy || store.expenses.any((e) => e.id == 'SIM-SUBSCRIPTION')
                  ? null
                  : () => _run(
                      () => store.addExpense(
                        WorkExpense(
                          id: 'SIM-SUBSCRIPTION',
                          minor: 1999,
                          ownerOnly: true,
                          category: 'Suscripción RiderBiz',
                          date: DateTime.now(),
                          note: 'Factura de ejemplo · sin cobro ni validez fiscal',
                        ),
                      ),
                    ),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Registrar factura ficticia de RiderBiz'),
            ),
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => RiderBizGradientAlertDialog(
                        title: const Text('Reiniciar solo la simulación'),
                        content: const Text(
                          'Se restablecerán sus 50 paquetes, tarifas, gastos e historial de ejemplo. Tu cuenta real se conserva.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Reiniciar'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true && mounted) {
                      await _run(widget.session.reset, close: true);
                    }
                  },
            icon: const Icon(Icons.restart_alt),
            label: const Text('Reiniciar escenario'),
          ),
          if (_error != null) Text(_error!),
        ]),
      ),
    );
  }
}
