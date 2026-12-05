import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart' as ml;
import 'package:path_provider/path_provider.dart';

import 'expense_receipt.dart';
import 'ticket_reading.dart';
import 'work_expense.dart';
import 'workspace_finance.dart';

class ExpenseBundle {
  const ExpenseBundle(this.archiveId, this.report);
  final String archiveId;
  final ExpenseReceipt report;
}

class ExpenseDocuments {
  const ExpenseDocuments();
  static const channel = MethodChannel('riderbiz/expense_documents');
  bool get available => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<ExpenseReceipt?> acquire({required bool scan}) async {
    final data = await channel.invokeMapMethod<String, dynamic>(scan ? 'scanPdf' : 'importPdf');
    return data == null ? null : ExpenseReceipt.fromJson(data);
  }
  Future<Uint8List> page(ExpenseReceipt receipt, int index) async =>
      (await channel.invokeMethod<Uint8List>('renderPage', {...receipt.toJson(), 'index': index}))!;
  /// Reads total, IVA and date of a scanned ticket on the phone (ML Kit, no
  /// network). The page image is deleted at once and the text is not kept.
  Future<TicketReading> readTicket(ExpenseReceipt receipt) async {
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/ticket-${DateTime.now().microsecondsSinceEpoch}.png');
    final recognizer = ml.TextRecognizer(script: ml.TextRecognitionScript.latin);
    try {
      await file.writeAsBytes(await page(receipt, 0), flush: true);
      final result = await recognizer.processImage(ml.InputImage.fromFilePath(file.path));
      final lines = [for (final block in result.blocks) for (final line in block.lines) line];
      lines.sort((a, b) => a.boundingBox.top.compareTo(b.boundingBox.top));
      // Words on the same printed row are joined, so «TOTAL ... 48,60» stays
      // on one line even when ML Kit splits it in two blocks.
      final rows = <({double top, double bottom, List<ml.TextLine> parts})>[];
      for (final line in lines) {
        final box = line.boundingBox;
        final row = rows.where((r) => box.center.dy > r.top && box.center.dy < r.bottom).firstOrNull;
        if (row == null) {
          rows.add((top: box.top, bottom: box.bottom, parts: [line]));
        } else {
          row.parts.add(line);
        }
      }
      return TicketReading.parse([
        for (final row in rows)
          ((row.parts..sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left)))
              .map((l) => l.text).join(' ')),
      ]);
    } finally {
      await recognizer.close();
      if (await file.exists()) await file.delete();
    }
  }
  Future<void> discard(ExpenseReceipt receipt) async {
    await channel.invokeMethod<void>('deleteDraft', receipt.toJson());
  }
  Future<void> verify(ExpenseReceipt receipt) async {
    await channel.invokeMethod<void>('verifyPdf', receipt.toJson());
  }
  Future<ExpenseBundle> bundle({required String account, required String period,
    required List<WorkExpense> expenses, required Set<String> includeDocuments,
    List<String> summary = const [], String sourceCsv = ''}) async {
    if (expenses.map((e) => e.id).toSet().length != expenses.length) {
      throw StateError('Hay gastos duplicados en el informe.');
    }
    final rows = <List<String>>[if (account.startsWith('SIMULACIÓN')) ['SIMULACIÓN · Datos ficticios'], ['Referencia', 'Fecha', 'Categoria', 'Importe', 'Moneda', 'Nota', 'Justificante']];
    final entries = <Map<String, Object>>[];
    for (final (index, expense) in expenses.indexed) {
      final ref = 'G${(index + 1).toString().padLeft(3, '0')}';
      final document = includeDocuments.contains(expense.id) ? expense.receipt : null;
      final name = document != null ? 'justificantes/$ref.pdf' : 'Sin justificante adjunto';
      final minor = expense.minor;
      rows.add([ref, dayLabel(expense.date.toLocal()), expense.category,
        '${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}', 'EUR', expense.note, name]);
      entries.add({'reference': ref, 'date': dayLabel(expense.date.toLocal()),
        'category': expense.category, 'amount': euro(minor), 'note': expense.note,
        'document': name, if (document case final pdf?) 'receipt': pdf.toJson()});
    }
    String quote(String value) {
      final safe = RegExp(r'^[\s]*[=+@\-]').hasMatch(value) ? "'$value" : value;
      return '"${safe.replaceAll('"', '""')}"';
    }
    final csv = rows.map((row) => row.map(quote).join(';')).join('\n');
    final result = (await channel.invokeMapMethod<String, dynamic>('buildBundle', {
      'account': account, 'period': period, 'expenses': entries, 'csv': csv,
      'summary': summary, 'sourceCsv': sourceCsv,
      'total': euro(expenses.fold<int>(0, (sum, e) => sum + e.minor)),
    }))!;
    return ExpenseBundle(result['archiveId'] as String,
      ExpenseReceipt.fromJson(Map<String, dynamic>.from(result['report'] as Map)));
  }
  Future<bool> saveBundle(ExpenseBundle bundle) async =>
    await channel.invokeMethod<bool>('saveBundle', {'archiveId': bundle.archiveId}) ?? false;
  Future<void> discardBundle(ExpenseBundle bundle) async {
    await channel.invokeMethod<void>('deleteBundle', {'archiveId': bundle.archiveId, 'reportId': bundle.report.fileId});
  }
}
