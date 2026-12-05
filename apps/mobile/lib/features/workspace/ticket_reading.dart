import 'vat_estimate.dart';

/// What RiderBiz could read on a scanned ticket (Danny, 05-12-2026). Read on
/// the phone only; the text is not kept. Every value is a proposal that the
/// rider reviews: nothing uncertain is filled in.
class TicketReading {
  const TicketReading({this.totalMinor, this.vatRate, this.date, this.fuel = false, this.repair = false});
  final int? totalMinor;
  /// 21, 10 or 4 when the ticket shows one rate; null when none or several.
  final int? vatRate;
  final DateTime? date;
  /// Fuel words on the ticket: suggests «Combustible».
  final bool fuel;
  /// Workshop words on the ticket: suggests «Reparaciones».
  final bool repair;
  bool get isEmpty => totalMinor == null && vatRate == null && date == null;
  /// The suggested category. A read ticket without fuel or workshop words
  /// (a supermarket, a parking) is «Otros gastos» (Danny, 05-12-2026).
  String? get category => fuel ? 'Combustible' : repair ? 'Reparaciones'
      : isEmpty ? null : 'Otros gastos';

  static final _amount = RegExp(r'(?<![\d.,])(\d{1,4}(?:[.]\d{3})*[.,]\d{2})(?![\d])');
  static final _rate = RegExp(r'(?<!\d)(21|10|4)(?:[.,]0{1,2})?\s?%');
  static final _date = RegExp(r'(?<!\d)(\d{1,2})[/.-](\d{1,2})[/.-](\d{4}|\d{2})(?!\d)');
  static final _totalWord = RegExp(r'\bTOTAL\b|\bIMPORTE\b|\bA PAGAR\b');
  static final _notTotal = RegExp(r'SUBTOTAL|BASE|CUOTA|TOTAL\s+IVA|IVA\s+TOTAL|ENTREGADO|EFECTIVO|CAMBIO|DEVOLUCI|PUNTOS|AHORRO|DESCUENTO');
  // Only words a supermarket ticket never prints: «LITROS» or «LT» also
  // appear on water or milk.
  static final _fuelWord = RegExp(r'GASOLINA|GASOLEO|GASÓLEO|GASOIL|DIESEL|DIÉSEL|CARBURANTE|SIN PLOMO|ADBLUE|SURTIDOR');
  static final _repairWord = RegExp(r'TALLER|REPARACI|MANO DE OBRA|NEUM[AÁ]TICO|RECAMBIO|PASTILLAS DE FRENO|CAMBIO DE ACEITE');

  static int? _minor(String text) {
    final clean = text.replaceAll(RegExp(r'[.](?=\d{3}\b)'), '').replaceAll(',', '.');
    final value = double.tryParse(clean);
    return value == null ? null : (value * 100).round();
  }

  /// [lines]: the OCR lines from top to bottom.
  static TicketReading parse(List<String> lines, {DateTime? now}) {
    final upper = [for (final line in lines) line.toUpperCase().trim()];
    // Total: the largest amount on a «TOTAL» line, or on the line after it
    // when the amount is printed below.
    final totals = <int>[];
    for (final (i, line) in upper.indexed) {
      if (!_totalWord.hasMatch(line) || _notTotal.hasMatch(line)) continue;
      var amounts = _amount.allMatches(line).map((m) => _minor(m.group(1)!)).whereType<int>().toList();
      if (amounts.isEmpty && i + 1 < upper.length && !_notTotal.hasMatch(upper[i + 1])) {
        amounts = _amount.allMatches(upper[i + 1]).map((m) => _minor(m.group(1)!)).whereType<int>().toList();
      }
      totals.addAll(amounts.where((a) => a > 0));
    }
    final total = totals.isEmpty ? null : totals.reduce((a, b) => a > b ? a : b);
    // IVA: only a single rate is proposed; mixed tickets stay for the rider.
    final rates = <int>{};
    for (final line in upper) {
      for (final match in _rate.allMatches(line)) {
        final rate = int.parse(match.group(1)!);
        if (VatEstimate.expenseRates.contains(rate)) rates.add(rate);
      }
    }
    // Date: the first valid date not in the future and at most 6 years old.
    DateTime? date;
    final today = now ?? DateTime.now();
    for (final line in upper) {
      for (final match in _date.allMatches(line)) {
        final day = int.parse(match.group(1)!), month = int.parse(match.group(2)!);
        var year = int.parse(match.group(3)!);
        if (year < 100) year += 2000;
        if (month < 1 || month > 12 || day < 1 || day > 31) continue;
        final candidate = DateTime(year, month, day);
        if (candidate.month != month || candidate.isAfter(today) ||
            candidate.isBefore(DateTime(today.year - 6, today.month, today.day))) {
          continue;
        }
        date = candidate;
        break;
      }
      if (date != null) break;
    }
    return TicketReading(totalMinor: total, vatRate: rates.length == 1 ? rates.single : null,
        date: date, fuel: upper.any(_fuelWord.hasMatch), repair: upper.any(_repairWord.hasMatch));
  }
}
