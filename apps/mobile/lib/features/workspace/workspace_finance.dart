import '../../data/local/riderbiz_database.dart';
import '../delivery_reports/delivery_report_service.dart';
import 'workspace_store.dart';
import 'vat_estimate.dart';
import 'workday_summary.dart' show pricedOutcomes;

String euro(int value) =>
    '${value < 0 ? '-' : ''}${value.abs() ~/ 100},${(value.abs() % 100).toString().padLeft(2, '0')} €';
String dayLabel(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

class WorkspaceFinance {
  WorkspaceFinance({
    required this.packages,
    required this.report,
    required this.expenses,
    required this.incomeWeeks,
    required this.expenseWeeks,
    required this.unpriced,
    this.completedServices,
    this.pendingServices,
    this.simulation = false,
    this.recentDailyIncome = const [],
    this.todayUnpriced = 0,
    this.vatRate = VatEstimate.generalRate,
  });
  final List<SyntheticPackage> packages;
  final DeliveryReport report;
  final List<WorkExpense> expenses;
  final List<int> incomeWeeks, expenseWeeks;
  final int unpriced;
  final int? completedServices, pendingServices;
  final bool simulation;
  final List<int> recentDailyIncome;
  final int todayUnpriced;
  /// Rate of the rider's territory; null where IVA does not apply.
  final int? vatRate;
  /// Income without IVA (Danny, 05-12-2026).
  int get income => report.totalMinorForCurrency('EUR');
  /// Expenses without IVA, by the rate on each ticket (unknown: whole).
  int get spending => expenses.fold(0, (n, e) => n + expenseBase(e, vatRate));
  static int expenseBase(WorkExpense e, int? territory) =>
      VatEstimate.base(e.minor, included: true, rate: territory == null ? null : e.vatRate);
  int get completed =>
      completedServices ??
      packages.where((p) => p.status == 'delivered').length;
  int get pending =>
      pendingServices ?? packages.where((p) => p.status != 'delivered').length;

  static Future<WorkspaceFinance> load(
    RiderBizDatabase db,
    WorkspaceStore store,
    DateTime month,
  ) async {
    final start = DateTime(month.year, month.month),
        end = DateTime(month.year, month.month + 1);
    // The legacy database is explicitly synthetic validation data. It is never
    // silently presented as real business income in the approved workspace.
    final packages = <SyntheticPackage>[];
    final grouped = <String, DeliveryReportLine>{};
    final actualJobs =
        [
          ...store.workloadHistory.expand(
            (load) => (load['jobs'] as List? ?? []).map(
              (j) => Map<String, dynamic>.from(j as Map),
            ),
          ),
          ...store.jobs,
        ].where(
          (j) =>
              (j['fixture'] != true || store.isSimulation) &&
              pricedOutcomes.contains(j['status']),
        );
    final incomes = List<int>.filled(5, 0), spends = List<int>.filled(5, 0);
    final vatRate = VatEstimate.rateForAreas(store.setup['areas']);
    final today = DateTime.now();
    final recentDays = {
      for (var i = 0; i < 7; i++)
        DateTime(today.year, today.month, today.day - 6 + i): i,
    };
    final dailyIncome = List<int>.filled(7, 0);
    var todayUnpriced = 0;
    int unpriced = 0, completed = 0;
    for (final job in actualJobs) {
      final raw = job['completedAt'] ?? job['updatedAt'];
      final date = raw is String ? DateTime.tryParse(raw)?.toLocal() : null;
      if (date == null) continue;
      final inMonth = !date.isBefore(start) && date.isBefore(end);
      final day = recentDays[DateTime(date.year, date.month, date.day)];
      if (!inMonth && day == null) continue;
      final gross = job['unitPriceMinorSnapshot'];
      // Income is shown without IVA (Danny, 05-12-2026).
      final price = gross is int && gross >= 0
          ? VatEstimate.base(gross, included: job['vatIncludedSnapshot'] == true, rate: vatRate)
          : gross;
      if (inMonth) completed++;
      if (price is! int ||
          price < 0 ||
          job['tariffId'] == null ||
          job['tariffVersionSnapshot'] is! int ||
          job['carrierId'] == null ||
          job['currencySnapshot'] is! String) {
        if (inMonth) unpriced++;
        if (day == 6) todayUnpriced++;
        continue;
      }
      if (day != null) {
        if (job['currencySnapshot'] == 'EUR') {
          dailyIncome[day] += price;
        } else if (day == 6) {
          todayUnpriced++;
        }
      }
      if (!inMonth) continue;
      final key =
          '${job['carrierId']}:${job['tariffId']}:${job['kind']}:$price';
      final previous = grouped[key];
      grouped[key] = DeliveryReportLine(
        operatorId: job['carrierId'] as String,
        operatorName:
            '${job['carrierName']} · ${job['kind'] == 'pickup' ? 'Recogidas' : 'Entregas'}',
        tariffId: job['tariffId'] as String,
        tariffVersion: job['tariffVersionSnapshot'] as int,
        unitPriceMinor: price,
        currency: job['currencySnapshot'] as String,
        deliveredCount: (previous?.deliveredCount ?? 0) + 1,
      );
      if (job['currencySnapshot'] == 'EUR') {
        incomes[(date.day - 1) ~/ 7] += price;
      } else {
        unpriced++;
      }
    }
    final report = DeliveryReport(
      periodStart: start.toUtc(),
      periodEnd: end.toUtc(),
      lines: grouped.values.toList(),
    );
    final expenses = store.expenses
        .where(
          (e) =>
              !e.date.isBefore(start) &&
              e.date.isBefore(end) &&
              (!store.isSimulation ||
                  store.setup['role'] != 'employee' ||
                  !e.ownerOnly),
        )
        .toList();
    for (final e in expenses) {
      spends[(e.date.toLocal().day - 1) ~/ 7] += expenseBase(e, vatRate);
    }
    return WorkspaceFinance(
      packages: packages,
      report: report,
      expenses: expenses,
      incomeWeeks: incomes,
      expenseWeeks: spends,
      unpriced: unpriced,
      completedServices: completed,
      pendingServices: store.jobs
          .where(
            (job) =>
                (job['fixture'] != true || store.isSimulation) &&
                ![
                  'delivered',
                  'collected',
                  'cancelled',
                  'rescheduled',
                ].contains(job['status']) &&
                job['resolved'] != true,
          )
          .length,
      simulation: store.isSimulation,
      recentDailyIncome: dailyIncome,
      todayUnpriced: todayUnpriced,
      vatRate: vatRate,
    );
  }

  String csv({required bool employee}) {
    String quote(String value) => '"${value.replaceAll('"', '""')}"';
    final rows = <List<String>>[
      if (simulation) ['SIMULACIÓN · DATOS FICTICIOS', '', '', '', ''],
      ['Tipo', 'Operador o categoría', 'Cantidad', 'Importe', 'Moneda'],
    ];
    if (!employee) {
      for (final line in report.lines) {
        rows.add([
          line.operatorName.endsWith(' · Recogidas') ? 'Recogida' : 'Entrega',
          line.operatorName,
          '${line.deliveredCount}',
          '${line.totalMinor ~/ 100}.${(line.totalMinor % 100).toString().padLeft(2, '0')}',
          line.currency,
        ]);
      }
    }
    if (employee) rows.add(['Servicios completados', '', '$completed', '', '']);
    for (final expense in expenses) {
      rows.add([
        'Gasto',
        expense.category,
        '1',
        '${expense.minor ~/ 100}.${(expense.minor % 100).toString().padLeft(2, '0')}',
        'EUR',
      ]);
    }
    return rows.map((r) => r.map(quote).join(';')).join('\n');
  }
}
