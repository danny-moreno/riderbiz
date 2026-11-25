import '../../theme/riderbiz_more_menu.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import 'expense_documents.dart';
import 'expense_receipt.dart';
import 'work_expense.dart';
import 'workspace_components.dart';
import 'workspace_finance.dart';

class ExpenseReceiptTile extends StatelessWidget {
  const ExpenseReceiptTile({required this.receipt, this.documents = const ExpenseDocuments(),
    this.onRemove, super.key});
  final ExpenseReceipt receipt;
  final ExpenseDocuments documents;
  final VoidCallback? onRemove;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.picture_as_pdf_outlined),
    title: Text(receipt.name, maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: Text('${receipt.pages} pág. · ${(receipt.bytes / 1024).ceil()} KB · Ver PDF'),
    trailing: onRemove == null ? null : IconButton(tooltip: 'Retirar justificante',
      onPressed: onRemove, icon: const Icon(Icons.close)),
    onTap: documents.available ? () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (_) => ExpensePdfPreview(receipt: receipt, documents: documents))) : null,
  );
}

class ExpensePdfPreview extends StatefulWidget {
  const ExpensePdfPreview({required this.receipt, this.documents = const ExpenseDocuments(), super.key});
  final ExpenseReceipt receipt;
  final ExpenseDocuments documents;
  @override
  State<ExpensePdfPreview> createState() => _ExpensePdfPreviewState();
}
class _ExpensePdfPreviewState extends State<ExpensePdfPreview> {
  int _index = 0;
  late Future<Uint8List> _page = widget.documents.page(widget.receipt, 0);
  void _go(int index) => setState(() { _index = index; _page = widget.documents.page(widget.receipt, index); });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context), title: Text(widget.receipt.name, maxLines: 2)),
    body: Column(children: [
      Expanded(child: FutureBuilder<Uint8List>(future: _page, builder: (context, result) {
        if (result.hasError) {
          return Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(
            mainAxisSize: MainAxisSize.min, children: [
              const Text('No he podido abrir este PDF. Comprueba que el justificante sigue guardado.'),
              TextButton(onPressed: () => _go(_index), child: const Text('Reintentar')),
            ])));
        }
        if (!result.hasData) { return const Center(child: CircularProgressIndicator()); }
        return InteractiveViewer(minScale: .5, maxScale: 5,
          child: Center(child: Image.memory(result.data!, gaplessPlayback: true)));
      })),
      SafeArea(top: false, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(tooltip: 'Página anterior', onPressed: _index == 0 ? null : () => _go(_index - 1), icon: const Icon(Icons.chevron_left)),
        Text('Página ${_index + 1} de ${widget.receipt.pages}'),
        IconButton(tooltip: 'Página siguiente', onPressed: _index + 1 == widget.receipt.pages ? null : () => _go(_index + 1), icon: const Icon(Icons.chevron_right)),
      ])),
    ]));
}

class ExpenseExportScreen extends StatefulWidget {
  const ExpenseExportScreen({required this.account, required this.period, required this.expenses,
    this.summary = const [], this.sourceCsv = '', this.documents = const ExpenseDocuments(), super.key});
  final String account, period, sourceCsv;
  final List<WorkExpense> expenses;
  final List<String> summary;
  final ExpenseDocuments documents;
  @override
  State<ExpenseExportScreen> createState() => _ExpenseExportScreenState();
}
class _ExpenseExportScreenState extends State<ExpenseExportScreen> {
  late final Set<String> _selected = {for (final e in widget.expenses) if (e.receipt != null) e.id};
  ExpenseBundle? _bundle;
  bool _busy = false;
  String? _error, _status;
  @override
  void dispose() {
    final bundle = _bundle;
    if (bundle != null) { unawaited(widget.documents.discardBundle(bundle).catchError((Object _) {})); }
    super.dispose();
  }
  Future<void> _generate() async {
    if (_busy) { return; }
    setState(() { _busy = true; _error = null; });
    try {
      final result = await widget.documents.bundle(account: widget.account, period: widget.period,
        expenses: widget.expenses, includeDocuments: Set.of(_selected), summary: widget.summary, sourceCsv: widget.sourceCsv);
      if (!mounted) {
        await widget.documents.discardBundle(result);
        return;
      }
      setState(() => _bundle = result);
    } catch (_) {
      if (mounted) { setState(() => _error = 'No se pudo preparar el paquete. Revisa los PDF o reduce el periodo. No se ha enviado nada.'); }
    } finally {
      if (mounted) { setState(() => _busy = false); }
    }
  }
  Future<void> _save() async {
    if (_busy || _bundle == null) { return; }
    setState(() { _busy = true; _status = null; _error = null; });
    try {
      final saved = await widget.documents.saveBundle(_bundle!);
      if (mounted && saved) { setState(() => _status = 'Paquete guardado. Puedes revisarlo y compartirlo con tu asesor.'); }
    } catch (_) {
      if (mounted) { setState(() => _error = 'No se pudo guardar el paquete. Puedes reintentarlo.'); }
    } finally {
      if (mounted) { setState(() => _busy = false); }
    }
  }
  @override
  Widget build(BuildContext context) => PopScope(canPop: !_busy, child: Scaffold(
    appBar: AppBar(actions: [const RiderBizMoreMenu()], toolbarHeight: RiderBizHeader.toolbarHeight(context), title: const Text('Informe y justificantes')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      workHeading(widget.account), Text(widget.period),
      Text('${widget.expenses.length} gastos · ${euro(widget.expenses.fold<int>(0, (sum, e) => sum + e.minor))}'),
      const SizedBox(height: 12),
      const Text('Revisa los justificantes que se incluirán. El paquete contiene el informe PDF, el listado de gastos y sus documentos.'),
      const SizedBox(height: 12),
      for (final (index, expense) in widget.expenses.indexed) WorkPanel(child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('G${(index + 1).toString().padLeft(3, '0')} · ${expense.category}', style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('${dayLabel(expense.date.toLocal())} · ${euro(expense.minor)}'),
          if (expense.receipt case final receipt?) ...[
            ExpenseReceiptTile(receipt: receipt, documents: widget.documents),
            CheckboxListTile(contentPadding: EdgeInsets.zero, title: const Text('Incluir PDF'),
              value: _selected.contains(expense.id), onChanged: _busy || _bundle != null ? null : (value) => setState(() {
                if (value == true) { _selected.add(expense.id); } else { _selected.remove(expense.id); }
              })),
          ] else const Text('Sin justificante adjunto'),
        ])),
      if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      if (_status != null) Text(_status!),
      if (_bundle case final bundle?) ...[
        ExpenseReceiptTile(receipt: bundle.report, documents: widget.documents),
        FilledButton.icon(onPressed: _busy ? null : _save, icon: const Icon(Icons.save_alt),
          label: Text(_busy ? 'Guardando…' : 'Guardar paquete')),
      ] else FilledButton.icon(onPressed: _busy || widget.expenses.isEmpty || !widget.documents.available ? null : _generate,
        icon: const Icon(Icons.folder_zip_outlined), label: Text(_busy ? 'Preparando…' : 'Generar paquete')),
      const SizedBox(height: 16),
    ])));
}
