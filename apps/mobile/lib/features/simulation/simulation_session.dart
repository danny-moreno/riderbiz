import '../../data/local/riderbiz_database.dart';
import '../operator_settings/operator_tariff_service.dart';
import '../workspace/workspace_store.dart';
import 'simulation_scenario.dart';

class SimulationSession {
  SimulationSession(this.store, this.database) {
    if (!store.isSimulation) {
      throw ArgumentError('A simulation workspace is required');
    }
  }
  static const databaseName = 'riderbiz_simulation_v1';
  final WorkspaceStore store;
  final RiderBizDatabase database;

  Future<void> load() async {
    await store.load();
    if (store.setup['simulationVersion'] == null) {
      await reset();
    } else if (!store.setup.containsKey('simulationTeamAccounts')) {
      await store.updateSimulationSetup((configuration) => {
        ...configuration,
        'simulationTeamAccounts': [
          if ((configuration['simulationWorkers'] as List? ?? const [])
              .any((worker) => worker['id'] == 'SIM-PAT')) SimulationScenario.teamAccount(DateTime.now()),
        ],
      });
    }
    if (store.setup['simulationFleetVersion'] == null) {
      await store.updateSimulationSetup((configuration) => {
        ...configuration,
        'simulationFleetVersion': 1,
        'simulationWorkers': [
          for (final raw in configuration['simulationWorkers'] as List? ?? const [])
            {
              ...Map<String, dynamic>.from(raw as Map),
              if (raw['id'] == 'SIM-PAT' && !raw.containsKey('vehicle'))
                'vehicle': SimulationScenario.teamVehicle,
            },
        ],
      });
    }
  }

  Future<void> reset({DateTime? at}) async {
    final now = at ?? DateTime.now();
    await database.transaction(() async {
      await database.delete(database.acceptedRouteSnapshots).go();
      await database.delete(database.operatorTariffs).go();
      await database.delete(database.logisticsOperators).go();
      for (final (i, op) in SimulationScenario.operators.indexed) {
        await OperatorTariffService(database).createInitialConfiguration(
          operatorId: op.$1,
          operatorName: op.$2,
          tariffId: 'SIM-TARIFF-$i',
          unitPriceMinor: op.$3,
          pickupUnitPriceMinor: op.$4,
          currency: 'EUR',
          validFrom: DateTime(now.year, now.month - 1),
        );
      }
      await store.resetSimulation(
        configuration: SimulationScenario.configuration(now),
        scenarioZones: SimulationScenario.zones,
        scenarioJobs: SimulationScenario.workload(),
        history: SimulationScenario.history(now),
        scenarioExpenses: SimulationScenario.expenses(now),
      );
    });
  }

  Future<void> sendWorkSummary() async {
    final closure = store.currentWorkdayClosure;
    final completed = store.jobs
        .where((j) => ['delivered', 'collected'].contains(j['status']))
        .length;
    await store.updateSimulationSetup((configuration) {
      final reports = configuration['simulationReports'] as List? ?? [];
      if (closure != null &&
          reports.any((r) => r['closureId'] == closure['id'])) {
        return configuration;
      }
      return {
        ...configuration,
        'simulationReports': [
          ...reports,
          {
            'worker': store.name,
            'completed': completed,
            if (closure != null) ...{
              'closureId': closure['id'],
              'delivered': closure['delivered'],
              'collected': closure['collected'],
              'rescheduledDeliveries': closure['rescheduledDeliveries'],
              'rescheduledPickups': closure['rescheduledPickups'],
            },
            'expensesMinor': closure != null
                ? (closure['expenses'] as List)
                      .where((e) => e['ownerOnly'] != true)
                      .fold<int>(0, (sum, e) => sum + (e['minor'] as int))
                : store.expenses
                      .where((e) => !e.ownerOnly)
                      .fold<int>(0, (n, e) => n + e.minor),
            'date': DateTime.now().toIso8601String(),
          },
        ],
      };
    });
  }
}
