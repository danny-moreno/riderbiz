import 'dart:convert';

import 'vat_estimate.dart';
import 'workday_summary.dart';
import 'workspace_store.dart';

enum AccountsPeriod { day, week, month }

class AccountsRange {
  AccountsRange(this.period, DateTime date) {
    final local = date.toLocal();
    final day = DateTime(local.year, local.month, local.day);
    start = switch (period) {
      AccountsPeriod.day => day,
      AccountsPeriod.week => DateTime(day.year, day.month, day.day - day.weekday + 1),
      AccountsPeriod.month => DateTime(day.year, day.month),
    };
    end = switch (period) {
      AccountsPeriod.day => DateTime(start.year, start.month, start.day + 1),
      AccountsPeriod.week => DateTime(start.year, start.month, start.day + 7),
      AccountsPeriod.month => DateTime(start.year, start.month + 1),
    };
  }
  /// Arbitrary local [from, to) span, used by the chart's weekly blocks.
  AccountsRange.between(DateTime from, DateTime to) : period = AccountsPeriod.week {
    start = from;
    end = to;
  }
  final AccountsPeriod period;
  late final DateTime start, end;
  bool contains(DateTime date) {
    final local = date.toLocal();
    return !local.isBefore(start) && local.isBefore(end);
  }
  DateTime move(int direction) => switch (period) {
    AccountsPeriod.day => DateTime(start.year, start.month, start.day + direction),
    AccountsPeriod.week => DateTime(start.year, start.month, start.day + 7 * direction),
    AccountsPeriod.month => DateTime(start.year, start.month + direction),
  };
  static const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun',
    'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
  String get label {
    String date(DateTime value) => '${value.day} ${_months[value.month - 1]} ${value.year}';
    if (period == AccountsPeriod.day) {
      return date(start);
    }
    if (period == AccountsPeriod.month) {
      return '${_months[start.month - 1]} ${start.year}';
    }
    final last = DateTime(end.year, end.month, end.day - 1);
    if (start.year == last.year && start.month == last.month) {
      return '${start.day}–${last.day} ${_months[last.month - 1]} ${last.year}';
    }
    return '${date(start)} – ${date(last)}';
  }

}

/// Read-only projection. Reuses the close's exact price and currency rules.
/// No prices, jobs, expenses or frozen reports are updated by this query.
class AccountsSnapshot {
  AccountsSnapshot._({required this.incomeByCurrency, required this.lines,
    required this.expenses, required this.unpriced, required this.completed,
    required this.undated, required this.vat, required this.vatRate});
  final Map<String, int> incomeByCurrency;
  final List<Map<String, dynamic>> lines;
  final List<WorkExpense> expenses;
  final int unpriced, completed, undated;
  /// Without IVA (Danny, 05-12-2026); rate null where IVA does not apply.
  int get income => vat?['incomeBase'] as int? ?? incomeByCurrency['EUR'] ?? 0;
  int get spending => expenses.fold<int>(0, (sum, e) => sum +
      VatEstimate.base(e.minor, included: true, rate: vatRate == null ? null : e.vatRate));
  int get result => income - spending;
  final int? vatRate;
  /// IVA of income and expenses, as estimated by [WorkdaySummary.build].
  final Map<String, dynamic>? vat;
  Map<String, int> get categories {
    final result = <String, int>{};
    for (final expense in expenses) {
      result[expense.category] = (result[expense.category] ?? 0) + expense.minor;
    }
    return result;
  }

  factory AccountsSnapshot.read(WorkspaceStore store, AccountsRange range, {required bool employee}) {
    final unique = <(String, String), Map<String, dynamic>>{};
    void add(String scope, Iterable<dynamic> jobs) {
      for (final raw in jobs) {
        final job = Map<String, dynamic>.from(raw as Map);
        if (job['id'] == null) {
          continue;
        }
        unique[(scope, job['id'].toString())] = job;
      }
    }
    for (final (index, load) in store.workloadHistory.indexed) {
      add(load['id']?.toString() ?? 'history-$index', load['jobs'] as List? ?? const []);
    }
    add(store.workdayId, store.jobs);
    final selected = <Map<String, dynamic>>[];
    var undated = 0;
    for (final entry in unique.entries) {
      final job = entry.value;
      if ((job['fixture'] == true && !store.isSimulation) ||
          !pricedOutcomes.contains(job['status'])) {
        continue;
      }
      final raw = job['completedAt'] ?? job['updatedAt'];
      final date = raw is String ? DateTime.tryParse(raw) : null;
      if (date == null) {
        undated++;
        continue;
      }
      if (!range.contains(date)) {
        continue;
      }
      selected.add({...job, 'id': jsonEncode([entry.key.$1, entry.key.$2])});
    }
    final expenseIds = <String, WorkExpense>{};
    for (final expense in store.expenses) {
      if (range.contains(expense.date) && (!employee || !expense.ownerOnly)) {
        expenseIds[expense.id] = expense;
      }
    }
    final expenses = expenseIds.values.toList()..sort((a, b) => b.date.compareTo(a.date));
    final vatRate = VatEstimate.rateForAreas(store.setup['areas']);
    final summary = selected.isEmpty ? null : WorkdaySummary.build(
      id: 'ACCOUNTS-READ-ONLY', worker: store.name, simulation: store.isSimulation,
      role: employee ? 'employee' : 'owner', at: range.end, jobs: selected, expenses: expenses,
      vat: (rate: vatRate));
    return AccountsSnapshot._(
      incomeByCurrency: Map<String, int>.from(summary?['incomeByCurrency'] as Map? ?? const {}),
      lines: [for (final line in summary?['lines'] as List? ?? const []) Map<String, dynamic>.from(line as Map)],
      expenses: expenses, unpriced: summary?['unpriced'] as int? ?? 0,
      completed: selected.length, undated: undated, vatRate: vatRate,
      vat: summary?['vat'] == null ? null : Map<String, dynamic>.from(summary!['vat'] as Map));
  }
}
