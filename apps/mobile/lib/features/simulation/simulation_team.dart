import 'package:flutter/material.dart';

import '../team/team_pairing.dart';
import '../team/team_screen.dart';
import '../workspace/workspace_finance.dart';
import '../workspace/workspace_store.dart';
import 'simulation_session.dart';

class SimulationTeamGateway implements TeamPairingGateway {
  SimulationTeamGateway(this.store) {
    if (!store.isSimulation) throw ArgumentError('Simulation store required');
  }
  final WorkspaceStore store;
  @override
  Future<TeamJoinTicket> issueWorkerTicket() async {
    final expires = DateTime.now().toUtc().add(const Duration(minutes: 4));
    final ticket = TeamJoinTicket(
      token:
          'SIMULATION_${DateTime.now().microsecondsSinceEpoch}_0000000000000000',
      expiresAt: expires,
    );
    await store.updateSimulationSetup(
      (configuration) => {
        ...configuration,
        'simulationTicket': ticket.token,
        'simulationTicketWorker': store.setup['role'] == 'employee'
            ? store.name
            : 'Sam · trabajador de prueba',
        'simulationTicketExpires': expires.toIso8601String(),
        'simulationTicketConsumed': false,
      },
    );
    return ticket;
  }

  @override
  Future<TeamJoinPreview> previewWorker(String opaqueToken) async {
    final expires = DateTime.tryParse(
      store.setup['simulationTicketExpires'] as String? ?? '',
    );
    if (opaqueToken != store.setup['simulationTicket'] ||
        store.setup['simulationTicketConsumed'] == true ||
        expires == null ||
        !expires.isAfter(DateTime.now().toUtc())) {
      throw StateError('Invalid simulation ticket');
    }
    return TeamJoinPreview(
      requestId: opaqueToken,
      workerName:
          store.setup['simulationTicketWorker'] as String? ??
          'Sam · trabajador de prueba',
      expiresAt: expires,
    );
  }

  @override
  Future<void> confirmWorker(String requestId) async {
    await store.updateSimulationSetup((configuration) {
      final expires = DateTime.tryParse(
        configuration['simulationTicketExpires'] as String? ?? '',
      );
      if (requestId != configuration['simulationTicket'] ||
          configuration['simulationTicketConsumed'] == true ||
          expires == null ||
          !expires.isAfter(DateTime.now().toUtc())) {
        throw StateError('Invalid simulation ticket');
      }
      return {
        ...configuration,
        'simulationTicketConsumed': true,
        'simulationWorkers': [
          ...(configuration['simulationWorkers'] as List? ?? []),
          {
            'id': requestId,
            'name':
                configuration['simulationTicketWorker'] as String? ??
                'Sam · trabajador de prueba',
          },
        ],
      };
    });
  }
}

class SimulationTeamScreen extends StatelessWidget {
  const SimulationTeamScreen({
    required this.session,
    required this.presentation,
    this.onAlerts,
    super.key,
  });
  final SimulationSession session;
  final AccountPresentation presentation;
  final VoidCallback? onAlerts;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: session.store,
    builder: (context, _) {
      final store = session.store;
      final gateway = SimulationTeamGateway(store);
      return TeamScreen(
        presentation: presentation,
        simulation: true,
        store: store,
        onAlerts: onAlerts,
        gateway: gateway,
        readQr: (_) async {
          final token = store.setup['simulationTicket'] as String?;
          if (token != null) {
            try {
              await gateway.previewWorker(token);
              return TeamJoinTicket(
                token: token,
                expiresAt: DateTime.parse(
                  store.setup['simulationTicketExpires'] as String,
                ),
              ).qrValue;
            } catch (_) {
              /* Create another fictitious worker below. */
            }
          }
          return (await gateway.issueWorkerTicket()).qrValue;
        },
        extraChildren: [
          const SizedBox(height: 20),
          const Text(
            'Ensayo local: el QR y el enlace son ficticios; no conectan dos cuentas reales.',
          ),
          if (presentation == AccountPresentation.employee)
            FilledButton.icon(
              onPressed: () async {
                try {
                  await session.sendWorkSummary();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Resumen guardado en el buzón simulado del autónomo.',
                        ),
                      ),
                    );
                  }
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'No se pudo guardar el resumen. Reintenta.',
                        ),
                      ),
                    );
                  }
                }
              },
              icon: const Icon(Icons.send_outlined),
              label: const Text('Enviar resumen de prueba'),
            ),
          if (presentation == AccountPresentation.owner) ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Resúmenes recibidos en la simulación'),
            children: [
              if ((store.setup['simulationReports'] as List? ?? []).isEmpty)
                const Padding(padding: EdgeInsets.all(12), child: Text('Todavía no hay resúmenes recibidos.')),
              for (final report in store.setup['simulationReports'] as List? ?? [])
                ListTile(title: Text(report['worker'] as String), subtitle: Text(
                  '${report['completed']} servicios completados · gastos ${euro(report['expensesMinor'] as int)}')),
            ],
          ),
        ],
      );
    },
  );
}
