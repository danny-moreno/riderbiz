import '../workspace/work_expense.dart';
import '../workspace/workday_summary.dart';

abstract final class SimulationScenario {
  static const operators = [
    ('SIM-DHL', 'DHL · prueba', 125, 95),
    ('SIM-GLS', 'GLS · prueba', 140, 100),
    ('SIM-SEUR', 'SEUR · prueba', 130, 105),
    ('SIM-CEX', 'Correos Express · prueba', 150, 110),
  ];

  static List<Map<String, dynamic>> workload({int count = 50}) =>
      List.generate(count, (i) {
        final z = i % 4, s = (i ~/ 4) % 5, op = operators[i % 4];
        return {
          'id': i + 1,
          'kind': i >= 40 ? 'pickup' : 'delivery',
          'status': 'pending',
          'zone': '${String.fromCharCode(65 + z)}${z + 1}',
          'stop': '$z-$s',
          'address': 'Calle de Prueba ${z + 1}, ${s + 1}',
          'cp': ['31610', '31600', '31001', '31015'][z],
          'lat': 42.812 + z * .003 + s * .001,
          'lon': -1.645 + z * .003 - s * .002,
          'carrierId': op.$1,
          'carrierName': op.$2,
          'fixture': true,
          'observationsEnabled': false,
          'observations': '',
        };
      });

  static List<Map<String, dynamic>> get zones => [
    for (var i = 0; i < 4; i++)
      {
        'id': 'SIM-ZONE-$i',
        'label': '${String.fromCharCode(65 + i)}${i + 1}',
        'name': 'Zona ficticia ${i + 1}',
        'color': [0xFF22C8B7, 0xFFB9F227, 0xFF9AB5D9, 0xFFE7AE82][i],
        'areaIds': <String>[],
        'target': 20,
        'x': i.isEven ? .04 : .67,
        'y': i < 2 ? .05 : .53,
        'w': .29,
        'h': .40,
      },
  ];

  static Map<String, dynamic> configuration(DateTime now) => {
    'completed': true,
    'role': 'owner',
    'country': 'España',
    'simulationVersion': 1,
    'simulationStartedAt': now.toIso8601String(),
    'workRouteId': 'SIM-WORKLOAD-${now.microsecondsSinceEpoch}',
    'operators': operators.map((op) => op.$2).toList(),
    'areas': <Map<String, dynamic>>[],
    'simulationTeamAccounts': [teamAccount(now)],
    'simulationFleetVersion': 1,
    'simulationWorkers': <Map<String, dynamic>>[
      <String, dynamic>{'id': 'SIM-PAT', 'name': 'Pat · trabajador de prueba', 'vehicle': teamVehicle},
    ],
  };

  static const teamVehicle = {'id': 'SIM-VAN-PAT', 'name': 'Peugeot Partner', 'plate': '0000 RBT'};

  // Separate persisted data for the already linked fictitious Pat account.
  static Map<String, dynamic> teamAccount(DateTime now) {
    const memberId = 'SIM-PAT', name = 'Pat · trabajador de prueba';
    final today = DateTime(now.year, now.month, now.day, 12);
    final yesterday = DateTime(now.year, now.month, now.day - 1, 12);
    List<Map<String, dynamic>> jobs(DateTime date, int operatorIndex) => [
      for (final kind in ['delivery', 'pickup']) {
        'id': '$memberId-${date.toIso8601String()}-$kind', 'kind': kind,
        'status': kind == 'pickup' ? 'collected' : 'delivered',
        'completedAt': date.toIso8601String(), 'fixture': true,
        'carrierId': operators[operatorIndex].$1, 'carrierName': operators[operatorIndex].$2,
        'tariffId': 'SIM-TARIFF-$operatorIndex', 'tariffVersionSnapshot': 1,
        'unitPriceMinorSnapshot': kind == 'pickup' ? operators[operatorIndex].$4 : operators[operatorIndex].$3,
        'currencySnapshot': 'EUR',
      },
    ];
    final current = jobs(today, 0), previous = jobs(yesterday, 1);
    final costs = [
      WorkExpense(id: 'SIM-PAT-FUEL', minor: 30, category: 'Combustible', date: today,
        note: 'Gasto ficticio de Pat'),
      WorkExpense(id: 'SIM-PAT-OTHER', minor: 50, category: 'Otros', date: yesterday),
    ];
    final routeId = 'SIM-PAT-${today.toIso8601String()}';
    return {'memberId': memberId, 'name': name, 'simulation': true,
      'receivedAt': now.toIso8601String(), 'workRouteId': routeId,
      'jobs': current, 'history': [{'id': 'SIM-PAT-PREVIOUS', 'jobs': previous}],
      'expenses': costs.map((e) => e.toJson()).toList(),
      'closures': [
        WorkdaySummary.build(id: routeId, worker: name, jobs: current,
          expenses: [costs.first], at: today, simulation: true, role: 'employee'),
        WorkdaySummary.build(id: 'SIM-PAT-PREVIOUS', worker: name, jobs: previous,
          expenses: [costs.last], at: yesterday, simulation: true, role: 'employee'),
      ]};
  }

  static List<Map<String, dynamic>> history(DateTime now) => [
    for (var week = 0; week < 3; week++)
      {
        'id': 'SIM-HISTORY-$week',
        'archivedAt': now.subtract(Duration(days: week + 1)).toIso8601String(),
        'jobs': [
          for (final job in workload().take(12))
            {
              ...job,
              'id': 'H$week-${job['id']}',
              'kind': (job['id'] as int) % 4 == 0 ? 'pickup' : 'delivery',
              'status': (job['id'] as int) % 4 == 0 ? 'collected' : 'delivered',
              'completedAt': now
                  .subtract(Duration(days: week + 1))
                  .toIso8601String(),
              'tariffId':
                  'SIM-TARIFF-${operators.indexWhere((op) => op.$1 == job['carrierId'])}',
              'tariffVersionSnapshot': 1,
              'unitPriceMinorSnapshot': (job['id'] as int) % 4 == 0
                  ? operators[((job['id'] as int) - 1) % 4].$4
                  : operators[((job['id'] as int) - 1) % 4].$3,
              'currencySnapshot': 'EUR',
            },
        ],
      },
  ];

  static List<WorkExpense> expenses(DateTime now) => [
    WorkExpense(
      id: 'SIM-FUEL',
      minor: 2500,
      category: 'Combustible',
      date: now,
      note: 'Justificante ficticio para practicar',
    ),
    WorkExpense(
      id: 'SIM-REPAIR',
      minor: 1500,
      category: 'Reparaciones',
      date: now,
      note: 'Mantenimiento de ejemplo',
    ),
  ];
}
