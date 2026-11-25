import 'dart:convert';

import 'workspace_store.dart';

/// Local simulation membership is the only linked-team source currently wired.
/// Name-only legacy summaries must never be attributed to another account.
class TeamAccounts {
  TeamAccounts._(this.available, this.members);
  factory TeamAccounts.unavailable() => TeamAccounts._(false, const []);
  final bool available;
  final List<TeamMemberAccount> members;
  factory TeamAccounts.read(WorkspaceStore store) {
    if (store.setup['role'] == 'employee' || !store.isSimulation) {
      return TeamAccounts._(false, const []);
    }
    final records = <String, Map<String, dynamic>>{};
    for (final raw in store.setup['simulationTeamAccounts'] as List? ?? const []) {
      final record = Map<String, dynamic>.from(raw as Map);
      final id = record['memberId'];
      if (id is! String || record['simulation'] != true ||
          DateTime.tryParse(record['receivedAt'] as String? ?? '') == null) {
        continue;
      }
      final previous = records[id];
      if (previous == null || DateTime.parse(record['receivedAt'] as String)
          .isAfter(DateTime.parse(previous['receivedAt'] as String))) {
        records[id] = record;
      }
    }
    final members = <String, TeamMemberAccount>{};
    for (final raw in store.setup['simulationWorkers'] as List? ?? const []) {
      final member = Map<String, dynamic>.from(raw as Map);
      final id = member['id'];
      if (id is! String || id.isEmpty) {
        continue;
      }
      final vehicle = member['vehicle'];
      String? field(String key) {
        final value = vehicle is Map ? vehicle[key] : null;
        return value is String && value.trim().isNotEmpty ? value.trim() : null;
      }
      members[id] = TeamMemberAccount._(id, member['name'] as String? ?? 'Repartidor', records[id],
        vehicleId: field('id'), vehicleName: field('name'), vehiclePlate: field('plate'));
    }
    return TeamAccounts._(true, members.values.toList());
  }
}

class TeamMemberAccount {
  TeamMemberAccount._(this.id, this.name, Map<String, dynamic>? record,
    {this.vehicleId, this.vehicleName, this.vehiclePlate})
      : _record = record == null ? null : jsonDecode(jsonEncode(record)) as Map<String, dynamic>;
  final String id, name;
  final String? vehicleId, vehicleName, vehiclePlate;
  DateTime? get receivedAt => DateTime.tryParse(_record?['receivedAt'] as String? ?? '');
  final Map<String, dynamic>? _record;
  bool get received => _record != null;

  /// Private memory projection, never the administrator's persistent workspace.
  WorkspaceStore project() {
    final data = jsonDecode(jsonEncode(_record ?? const <String, dynamic>{})) as Map<String, dynamic>;
    List<Map<String, dynamic>> maps(dynamic rows) => [
      for (final row in rows as List? ?? const []) Map<String, dynamic>.from(row as Map),
    ];
    List<WorkExpense> expenses(dynamic rows) => [
      for (final row in maps(rows))
        if (row['ownerOnly'] != true) WorkExpense.fromJson({...row}..remove('receipt')),
    ];
    final closures = <Map<String, dynamic>>[];
    for (final closure in maps(data['closures'])) {
      final sharedExpenses = expenses(closure['expenses']);
      final cost = sharedExpenses.fold<int>(0, (sum, e) => sum + e.minor);
      closures.add({...closure, 'worker': name, 'simulation': true,
        'expenses': sharedExpenses.map((e) => e.toJson()).toList(),
        'expensesMinor': cost,
        'resultEurMinor': ((closure['incomeByCurrency'] as Map?)?['EUR'] as int? ?? 0) - cost});
    }
    return WorkspaceStore(memoryOnly: true, isSimulation: true)
      ..name = name
      ..setup = {'role': 'owner', 'workRouteId': data['workRouteId'] ?? 'TEAM-$id',
        'workdayClosures': closures}
      ..jobs = maps(data['jobs'])
      ..workloadHistory = maps(data['history'])
      ..expenses = expenses(data['expenses']);
  }
}
