/// IVA estimado de la contabilidad (approved by Danny, 05-12-2026).
///
/// Administrative support, not tax advice (DEC-2026-001): RiderBiz estimates
/// the IVA of the rider's income and expenses so the result is shown without
/// IVA, as on the invoices. It files nothing and leaves IRPF out.
///
/// Income: each tariff says whether the prices the rider agreed include IVA.
/// The general rate applies to delivery and pickup services (art. 90 Ley
/// 37/1992). In Canarias (IGIC) and Ceuta and Melilla (IPSI) IVA does not
/// apply: nothing is estimated there.
/// Expenses: the IVA rate printed on the ticket (21, 10 or 4 %), or unknown,
/// in which case the expense counts whole, as before.
abstract final class VatEstimate {
  static const generalRate = 21;
  static const expenseRates = [21, 10, 4];

  /// Postcode prefixes where IVA does not apply: Las Palmas, Santa Cruz de
  /// Tenerife, Ceuta, Melilla.
  static const _outside = ['35', '38', '51', '52'];

  /// The rate for the rider's income: by the postcodes of their work areas
  /// (most of them). Null where IVA does not apply.
  static int? rateForAreas(Object? areas) {
    final cps = [
      for (final a in (areas is List ? areas : const []))
        if (a is Map) for (final cp in (a['cps'] as List? ?? const [])) '$cp',
    ];
    final outside = cps.where((cp) => _outside.any(cp.startsWith)).length;
    return cps.isNotEmpty && outside * 2 > cps.length ? null : generalRate;
  }

  /// The amount without IVA.
  static int base(int amount, {required bool included, required int? rate}) =>
      !included || rate == null ? amount : (amount * 100 / (100 + rate)).round();

  /// The IVA of the amount.
  static int vat(int amount, {required bool included, required int? rate}) {
    if (rate == null) return 0;
    return included
        ? amount - base(amount, included: true, rate: rate)
        : (amount * rate / 100).round();
  }
}
