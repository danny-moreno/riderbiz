import '../../theme/riderbiz_more_menu.dart';
import '../simulation/simulation_session.dart';
import '../simulation/simulation_team.dart';

import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import '../../data/local/riderbiz_database.dart';
import '../operator_settings/operator_rates_screen.dart';
import '../workspace/workspace_store.dart';
import '../startup/pending_access_reminder.dart';
import '../team/team_screen.dart';
import '../team/team_pairing.dart';

class AccountAdministrationScreen extends StatelessWidget {
  const AccountAdministrationScreen({
    required this.database,
    this.presentation = AccountPresentation.owner,
    this.pairingGateway,
    this.simulationSession,
    this.store,
    super.key,
  });
  /// Keeps «Entrego en `<red>`» in Operadores y tarifas (RB-PUNTO-001).
  final WorkspaceStore? store;
  final RiderBizDatabase database;
  final AccountPresentation presentation;
  final TeamPairingGateway? pairingGateway;
  final SimulationSession? simulationSession;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context), title: const Text('Administrar cuenta')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Controla tu cuenta. Impulsa tu negocio.',
          style: TextStyle(
            fontSize: 14.3,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(height: 20),
        if (presentation == AccountPresentation.owner)
          ListTile(
            leading: const Icon(Icons.payments_outlined),
            title: const Text('Operadores y tarifas'),
            subtitle: const Text('Importe por entrega y por recogida'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => OperatorRatesScreen(database: database, store: store),
              ),
            ),
          ),
        ListTile(
          leading: const Icon(Icons.groups_outlined),
          title: Text(
            presentation == AccountPresentation.owner
                ? 'Equipo'
                : 'Unirse al equipo',
          ),
          subtitle: Text(
            presentation == AccountPresentation.owner
                ? 'Agregar trabajador mediante su QR'
                : 'Genera tu QR para el autónomo',
          ),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => simulationSession != null
                  ? SimulationTeamScreen(
                      session: simulationSession!,
                      presentation: presentation,
                    )
                  : TeamScreen(
                      presentation: presentation,
                      gateway: pairingGateway,
                    ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        const PendingAccessReminder(),
        const SizedBox(height: 12),
        const Text(
          'La protección al abrir la app y su gestión mediante contraseña y huella '
          'requieren conectar y validar el servicio de identidad. Esta versión de validación '
          'no protege el acceso con credenciales.',
        ),
      ],
    ),
  );
}
