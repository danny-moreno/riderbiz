/// How long a ticket must be kept (Danny, 05-12-2026): the longest legal
/// period for a self-employed rider in Spain, 6 years from the close of the
/// financial year (art. 30 Código de Comercio; it covers the 4 years of
/// art. 66 and 70 LGT, counted from the end of the filing period).
/// Information for the rider; RiderBiz is not tax advice.
abstract final class ReceiptRetention {
  static const years = 6;

  /// Last day to keep the ticket of an expense made on [date].
  static DateTime keepUntil(DateTime date) => DateTime(date.year + years, 12, 31);

  static const title = 'La foto NO sustituye al ticket original';

  /// Danny, 05-12-2026: short and clear. The photo is not a certified
  /// digitisation (Orden EHA/962/2007): only for the advisor's reports. Only
  /// deductible expenses (invoice or ticket with the rider's NIF) are added.
  static List<String> lines(DateTime date) {
    final until = keepUntil(date);
    return [
      'RiderBiz la usa solo para preparar los informes para tu asesor.',
      'Añade solo gastos deducibles: factura o ticket con tu NIF.',
      'Entrega el original a tu asesor o guárdalo hasta el ${until.day}/${until.month}/${until.year} '
          '($years años). RiderBiz no se hace responsable de él.',
    ];
  }

  static String line(DateTime date) => '$title. ${lines(date).join(' ')}';
}
