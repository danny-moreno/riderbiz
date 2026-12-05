import 'dart:convert';

import '../operator_identification/operator_evidence.dart' show shownOperator;
import 'vat_estimate.dart';
import 'work_expense.dart';

/// RB-PUNTO-001: a pending delivery left at a pickup point of its operator's
/// network. Danny, 05-12-2026: it is paid like a delivery, with the
/// delivery tariff the rider set for that operator.
const deliveredAtPoint = 'delivered_point';

/// Results that carry an amount: delivered (also at a pickup point) and
/// collected.
const pricedOutcomes = ['delivered', 'collected', deliveredAtPoint];

/// A tariff completed after a close, and whether its prices include IVA.
typedef LaterTariff = ({String id, int version, int? delivery, int? pickup, String currency, bool vatIncluded});

/// Frozen operational close. It is not a tax return or an invoice.
abstract final class WorkdaySummary {
  static Map<String, dynamic> withoutRecipient(Map<String, dynamic> job) => {
    for (final key in const [
      'id',
      'kind',
      'status',
      'fixture',
      'carrierId',
      'carrierName',
      'tariffId',
      'tariffVersionSnapshot',
      'unitPriceMinorSnapshot',
      'currencySnapshot',
      'vatIncludedSnapshot',
      'completedAt',
      'updatedAt',
      'attempts',
      'resolved',
      'retryToday',
      'returnedToOperator',
      'operatorReassignment',
      'returnedAt',
      'rescheduleKey',
      'scheduledFor',
      // Operator label and origin («GLS (Logisfashion)»): not personal data.
      'visibleBrand',
      'tariffAppliedAfterClose',
      // RB-PUNTO-001: network id (no point location); `tariffPending` only
      // on closes made before 05-12-2026.
      'pickupNetwork',
      'tariffPending',
    ])
      if (job.containsKey(key)) key: job[key],
  };

  /// Services of a closed day with no amount at all take the tariff the
  /// rider completed later (approved by Danny, 22/11/2026). A service that
  /// already has an amount is never touched. Each priced service is marked
  /// `tariffAppliedAfterClose`; amounts stay estimates until reconciled.
  static bool unpriced(Map job) {
    if (!pricedOutcomes.contains(job['status'])) return false;
    final price = job['unitPriceMinorSnapshot'], currency = job['currencySnapshot'];
    final version = job['tariffVersionSnapshot'];
    return price is! int || price < 0 || currency is! String ||
        !RegExp(r'^[A-Z]{3}$').hasMatch(currency) || version is! int || version < 1 || job['tariffId'] == null;
  }

  static Map<String, dynamic>? withLaterTariffs(Map<String, dynamic> closure,
      Map<String, LaterTariff> tariffs, DateTime at) {
    var changed = 0;
    final jobs = [
      for (final raw in (closure['jobs'] as List? ?? const []))
        () {
          final job = Map<String, dynamic>.from(raw as Map);
          final tariff = tariffs[job['carrierId']];
          final price = job['kind'] == 'pickup' ? tariff?.pickup : tariff?.delivery;
          if (!unpriced(job) || tariff == null || price == null || job['fixture'] == true) return job;
          changed++;
          return {...job, 'tariffId': tariff.id, 'tariffVersionSnapshot': tariff.version,
            'unitPriceMinorSnapshot': price, 'currencySnapshot': tariff.currency,
            'vatIncludedSnapshot': tariff.vatIncluded,
            'tariffAppliedAfterClose': at.toIso8601String()};
        }(),
    ];
    if (changed == 0) return null;
    final rebuilt = build(
      id: closure['id'] as String, worker: closure['worker'] as String? ?? '', jobs: jobs,
      expenses: [for (final e in (closure['expenses'] as List? ?? const []))
        WorkExpense.fromJson(Map<String, dynamic>.from(e as Map))],
      at: DateTime.parse(closure['closedAt'] as String), simulation: closure['simulation'] == true,
      role: closure['role'] as String? ?? 'owner',
      vat: closure['vat'] is Map ? (rate: (closure['vat'] as Map)['rate'] as int?) : null);
    return {...closure, ...rebuilt,
      'tariffsAppliedAfterClose': ((closure['tariffsAppliedAfterClose'] as int?) ?? 0) + changed};
  }

  static Map<String, dynamic> build({
    required String id,
    required String worker,
    required List<Map<String, dynamic>> jobs,
    required List<WorkExpense> expenses,
    required DateTime at,
    required bool simulation,
    required String role,
    /// The IVA estimate (Danny, 05-12-2026): the rate of the rider's
    /// territory, null where IVA does not apply. Without it (closes made
    /// before), no estimate is made.
    ({int? rate})? vat,
  }) {
    final rate = vat?.rate;
    // IVA on the totals, as on an invoice: prices with IVA and without.
    var grossWithVat = 0, netWithoutVat = 0;
    if (jobs.isEmpty) throw StateError('No hay servicios para cerrar.');
    final ids = <String>{};
    final income = <String, int>{};
    final lines = <String, Map<String, dynamic>>{};
    var delivered = 0,
        collected = 0,
        failedDeliveries = 0,
        failedPickups = 0,
        pending = 0,
        cancelled = 0,
        unpriced = 0,
        deliveredAtPointCount = 0,
        rescheduledDeliveries = 0,
        rescheduledPickups = 0;
    for (final job in jobs) {
      if (job['id'] == null || !ids.add(job['id'].toString())) {
        throw StateError('La carga contiene identificadores duplicados.');
      }
      final kind = job['kind'];
      if (!['delivery', 'pickup'].contains(kind)) {
        throw StateError('Tipo de servicio desconocido.');
      }
      switch (job['status']) {
        case 'delivered':
          if (kind != 'delivery') throw StateError('Resultado incompatible.');
          delivered++;
        case 'collected':
          if (kind != 'pickup') throw StateError('Resultado incompatible.');
          collected++;
        case deliveredAtPoint:
          if (kind != 'delivery') throw StateError('Resultado incompatible.');
          deliveredAtPointCount++;
        case 'absent':
          failedDeliveries++;
        case 'not_collected':
          failedPickups++;
        case 'cancelled':
          cancelled++;
        case 'rescheduled':
          if (kind == 'pickup') {
            rescheduledPickups++;
          } else {
            rescheduledDeliveries++;
          }
        case 'pending':
          pending++;
        default:
          throw StateError('Resultado desconocido en la carga.');
      }
      if (!pricedOutcomes.contains(job['status'])) continue;
      final price = job['unitPriceMinorSnapshot'];
      final currency = job['currencySnapshot'];
      final version = job['tariffVersionSnapshot'];
      if (price is! int ||
          price < 0 ||
          currency is! String ||
          !RegExp(r'^[A-Z]{3}$').hasMatch(currency) ||
          version is! int ||
          version < 1 ||
          job['tariffId'] == null ||
          job['carrierId'] == null ||
          (job['fixture'] == true && !simulation)) {
        unpriced++;
        continue;
      }
      income[currency] = (income[currency] ?? 0) + price;
      final included = job['vatIncludedSnapshot'] == true;
      if (currency == 'EUR') {
        if (included) {
          grossWithVat += price;
        } else {
          netWithoutVat += price;
        }
      }
      final key = jsonEncode([
        job['carrierId'],
        job['tariffId'],
        version,
        kind,
        price,
        currency,
        included,
      ]);
      final line = lines.putIfAbsent(
        key,
        () => {
          'operator': job['carrierName'] ?? job['carrierId'],
          'kind': kind,
          'priceMinor': price,
          'currency': currency,
          'tariffVersion': version,
          'vatIncluded': included,
          'count': 0,
          'totalMinor': 0,
        },
      );
      line['count'] = (line['count'] as int) + 1;
      line['totalMinor'] = (line['totalMinor'] as int) + price;
      // Without IVA, for the views (Danny, 05-12-2026).
      if (vat != null && currency == 'EUR') {
        line['netTotalMinor'] = VatEstimate.base(line['totalMinor'] as int, included: included, rate: rate);
      }
    }
    final uniqueExpenses = {for (final e in expenses) e.id: e};
    final expenseMinor = uniqueExpenses.values.fold<int>(
      0,
      (sum, e) => sum + e.minor,
    );
    final incomeBase = netWithoutVat + VatEstimate.base(grossWithVat, included: true, rate: rate);
    final incomeVat = VatEstimate.vat(netWithoutVat, included: false, rate: rate) +
        VatEstimate.vat(grossWithVat, included: true, rate: rate);
    // Expenses: the rate on the ticket; unknown counts whole.
    var expenseBase = 0, expenseVat = 0, expensesUnknown = 0;
    for (final e in uniqueExpenses.values) {
      final ticketRate = rate == null ? null : e.vatRate;
      if (rate != null && ticketRate == null) expensesUnknown++;
      expenseBase += VatEstimate.base(e.minor, included: true, rate: ticketRate);
      expenseVat += VatEstimate.vat(e.minor, included: true, rate: ticketRate);
    }
    return jsonDecode(
      jsonEncode({
        'id': id,
        'worker': worker,
        'closedAt': at.toIso8601String(),
        'simulation': simulation,
        'role': role,
        'total': jobs.length,
        'delivered': delivered,
        'collected': collected,
        'deliveredAtPoint': deliveredAtPointCount,
        'failedDeliveries': failedDeliveries,
        'returnedToOperator': jobs.where((job) =>
            job['kind'] == 'delivery' && job['status'] == 'absent' &&
            job['resolved'] == true && job['returnedToOperator'] == true).length,
        'failedPickups': failedPickups,
        'pending': pending,
        'cancelled': cancelled,
        'unpriced': unpriced,
        'rescheduledDeliveries': rescheduledDeliveries,
        'rescheduledPickups': rescheduledPickups,
        'incomeByCurrency': income,
        'lines': lines.values.toList(),
        'expensesMinor': expenseMinor,
        'resultEurMinor': (income['EUR'] ?? 0) - expenseMinor,
        if (vat != null) 'vat': {
          'rate': rate,
          'incomeBase': incomeBase,
          'incomeVat': incomeVat,
          'expenseBase': expenseBase,
          'expenseVat': expenseVat,
          'expensesUnknown': expensesUnknown,
          'resultBase': incomeBase - expenseBase,
        },
        'expenses': uniqueExpenses.values.map((e) => e.toJson()).toList(),
        'jobs': [for (final job in jobs) withoutRecipient(job)],
      }),
    ) as Map<String, dynamic>;
  }

  /// Last-mile operator with the origin printed on the label
  /// («GLS (Logisfashion)») and its package count. Information only: the
  /// accounting lines use the last-mile operator alone (RB-OPS-001).
  static Map<String, int> viaCounts(List jobs) {
    final counts = <String, int>{};
    for (final job in jobs.cast<Map>()) {
      final label = job['visibleBrand'];
      if (label is! String) continue;
      // «Ecoscooting (Cainiao)»; closures saved earlier wrote «X · vía Y».
      final shown = shownOperator(label);
      if (shown.contains('(')) counts[shown] = (counts[shown] ?? 0) + 1;
    }
    return counts;
  }

  static String csv(Map<String, dynamic> summary, {required bool employee}) {
    String q(Object? v) => '"${v.toString().replaceAll('"', '""')}"';
    String money(int n) =>
        '${n < 0 ? '-' : ''}${n.abs() ~/ 100}.${(n.abs() % 100).toString().padLeft(2, '0')}';
    final rows = <List<Object?>>[
      if (summary['simulation'] == true) ['SIMULACIÓN · DATOS FICTICIOS'],
      ['Cierre', summary['id'], summary['closedAt']],
      ['Resultado', 'Cantidad'],
      ['Entregas efectuadas', summary['delivered']],
      ['Recogidas efectuadas', summary['collected']],
      ['Entregas en punto de recogida (tarifa de entrega)', summary['deliveredAtPoint'] ?? 0],
      ['Entregas no efectuadas', summary['failedDeliveries']],
      ['Recogidas no efectuadas', summary['failedPickups']],
      ['Entregas devueltas al operador', summary['returnedToOperator'] ?? 0],
      ['Pendientes', summary['pending']],
      ['Cancelados', summary['cancelled']],
      ['Entregas para otro día', summary['rescheduledDeliveries'] ?? 0],
      ['Recogidas para otro día', summary['rescheduledPickups'] ?? 0],
      ['Servicios reprogramados', 'Tipo', 'Fecha'],
      for (final job in summary['jobs'] as List)
        if (job['status'] == 'rescheduled')
          [
            job['id'],
            job['kind'] == 'pickup' ? 'Recogida' : 'Entrega',
            job['scheduledFor'],
          ],
      if (!employee) ...[
        ['Servicios sin tarifa completa', summary['unpriced']],
        ['Operador', 'Tipo', 'Cantidad', 'Importe', 'Moneda'],
        for (final line in summary['lines'] as List)
          [
            line['operator'],
            line['kind'] == 'pickup' ? 'Recogida' : 'Entrega',
            line['count'],
            money(line['totalMinor'] as int),
            line['currency'],
          ],
      ],
      if (viaCounts(summary['jobs'] as List).isNotEmpty) ...[
        ['Operador de última milla · origen', 'Paquetes'],
        for (final entry in viaCounts(summary['jobs'] as List).entries) [entry.key, entry.value],
      ],
      if (!employee && summary['vat'] is Map) ...[
        if ((summary['vat'] as Map)['rate'] == null)
          ['IVA no aplicable en Canarias, Ceuta y Melilla: RiderBiz no estima el IGIC ni el IPSI']
        else ...[
          ['IVA estimado · apoyo, no presenta impuestos', 'Importe', 'Moneda'],
          ['Ingresos sin IVA', money((summary['vat'] as Map)['incomeBase'] as int), 'EUR'],
          ['IVA de tus ingresos', money((summary['vat'] as Map)['incomeVat'] as int), 'EUR'],
          ['Gastos sin IVA', money((summary['vat'] as Map)['expenseBase'] as int), 'EUR'],
          ['IVA de tus gastos', money((summary['vat'] as Map)['expenseVat'] as int), 'EUR'],
          ['Resultado sin IVA', money((summary['vat'] as Map)['resultBase'] as int), 'EUR'],
          if (((summary['vat'] as Map)['expensesUnknown'] as int? ?? 0) > 0)
            ['Gastos con IVA sin indicar (cuentan enteros)', (summary['vat'] as Map)['expensesUnknown']],
        ],
      ],
      ['Gasto', 'Importe', 'Moneda'],
      for (final expense in summary['expenses'] as List)
        if (!employee || expense['ownerOnly'] != true)
          [expense['category'], money(expense['minor'] as int), 'EUR'],
    ];
    return rows.map((r) => r.map(q).join(';')).join('\n');
  }
}
