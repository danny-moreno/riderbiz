import 'expense_receipt.dart';
import 'vat_estimate.dart';

class WorkExpense {
  const WorkExpense({
    required this.id,
    required this.minor,
    required this.category,
    required this.date,
    this.note = '',
    this.ownerOnly = false,
    this.receipt,
    this.vatRate,
  });
  final String id;
  final int minor;
  final String category;
  final DateTime date;
  final String note;
  final bool ownerOnly;
  final ExpenseReceipt? receipt;
  /// IVA rate on the ticket (21, 10 or 4); null when unknown («No sé») or
  /// for expenses saved before 05-12-2026.
  final int? vatRate;
  Map<String, Object> toJson() => {
    'id': id,
    'minor': minor,
    'category': category,
    'date': date.toIso8601String(),
    'note': note,
    if (ownerOnly) 'ownerOnly': true,
    'vatRate': ?vatRate,
    if (receipt case final document?) 'receipt': document.toJson(),
  };
  factory WorkExpense.fromJson(Map<String, dynamic> row) {
    final minor = row['minor'] as int;
    if (minor <= 0) throw const FormatException('Invalid expense');
    return WorkExpense(
      id: row['id'] as String,
      minor: minor,
      category: row['category'] as String,
      date: DateTime.parse(row['date'] as String),
      note: row['note'] as String? ?? '',
      ownerOnly: row['ownerOnly'] == true,
      vatRate: row['vatRate'] is int && VatEstimate.expenseRates.contains(row['vatRate'])
          ? row['vatRate'] as int : null,
      receipt: row['receipt'] == null ? null
        : ExpenseReceipt.fromJson(Map<String, dynamic>.from(row['receipt'] as Map)),
    );
  }
}
