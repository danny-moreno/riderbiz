import '../../theme/riderbiz_more_menu.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import '../../theme/riderbiz_action_spacing.dart';
import 'package:flutter/services.dart';

import '../../theme/riderbiz_gradients.dart';
import '../../theme/riderbiz_logo.dart';
import '../../theme/riderbiz_palette.dart';
import '../operator_settings/operator_rates_screen.dart' show formatRateMinor, parseRateMinor;
import 'expense_document_views.dart';
import 'expense_documents.dart';
import 'expense_receipt.dart';
import 'receipt_retention.dart';
import 'ticket_reading.dart';
import 'vat_estimate.dart';
import 'workspace_finance.dart';
import 'workspace_store.dart';

class ExpenseEditor extends StatefulWidget {
  const ExpenseEditor({required this.store, this.documents = const ExpenseDocuments(), super.key});
  final WorkspaceStore store;
  final ExpenseDocuments documents;
  @override
  State<ExpenseEditor> createState() => _ExpenseEditorState();
}

class _ExpenseEditorState extends State<ExpenseEditor> {
  final _amount = TextEditingController(), _note = TextEditingController();
  final _focus = FocusNode();
  final _id = 'EXP-${DateTime.now().microsecondsSinceEpoch}';
  String _category = 'Combustible';
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  ExpenseReceipt? _receipt;
  /// IVA on the ticket (Danny, 05-12-2026): 21, 10, 4 or null («No sé»).
  int? _vatRate = VatEstimate.generalRate;
  bool _busy = false, _committed = false, _saving = false, _reading = false;
  /// What the ticket reading filled in, for the review line (null: not read).
  List<String>? _readFields;
  String? _error, _amountError;
  @override
  void initState() {
    super.initState();
    _focus.addListener(_focused);
  }
  void _focused() { if (mounted) { setState(() {}); } }
  void _discard(ExpenseReceipt receipt) => unawaited(widget.documents.discard(receipt).catchError((Object _) {}));
  @override
  void dispose() {
    if (!_committed && !_saving && _receipt != null) { _discard(_receipt!); }
    _amount.dispose(); _note.dispose(); _focus.dispose();
    super.dispose();
  }
  Future<void> _acquire(bool scan) async {
    if (_busy) { return; }
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _saving = false; _error = null; });
    try {
      final receipt = await widget.documents.acquire(scan: scan);
      if (!mounted) {
        if (receipt != null) { _discard(receipt); }
        return;
      }
      if (receipt != null) {
        final previous = _receipt;
        setState(() { _receipt = receipt; _reading = true; });
        if (previous != null) { _discard(previous); }
        await _readTicket(receipt);
      }
    } on PlatformException catch (error) {
      if (mounted) { setState(() => _error = error.message ?? 'No se pudo preparar el PDF. Puedes reintentarlo.'); }
    } catch (_) {
      if (mounted) { setState(() => _error = 'No se pudo preparar el PDF. Puedes reintentarlo.'); }
    } finally {
      if (mounted) { setState(() => _busy = false); }
    }
  }
  /// Fills in what the ticket shows (Danny, 05-12-2026). Never overwrites
  /// an amount the rider already typed; everything stays editable.
  Future<void> _readTicket(ExpenseReceipt receipt) async {
    TicketReading reading;
    try {
      reading = await widget.documents.readTicket(receipt);
    } catch (_) {
      reading = const TicketReading();
    }
    if (!mounted) return;
    final filled = <String>[];
    setState(() {
      _reading = false;
      if (reading.totalMinor case final total? when _amount.text.trim().isEmpty) {
        _amount.text = formatRateMinor(total);
        _amountError = null;
        filled.add('importe');
      }
      if (reading.vatRate case final rate?) {
        _vatRate = rate;
        filled.add('IVA');
      }
      if (reading.date case final date?) {
        _date = DateUtils.dateOnly(date);
        filled.add('fecha');
      }
      if (reading.category case final category?) {
        _category = category;
        filled.add('categoría');
      }
      _readFields = filled;
    });
  }

  Widget _readLine(BuildContext context) {
    final colors = RiderBizColors.of(context);
    final style = Theme.of(context).textTheme.bodySmall;
    if (_reading) {
      return Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [
        const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
        const SizedBox(width: 8), Expanded(child: Text('Leyendo el ticket…', style: style)),
      ]));
    }
    final fields = _readFields;
    if (fields == null) return const SizedBox.shrink();
    final read = fields.contains('importe');
    final text = fields.isEmpty ? 'No he podido leer el ticket. Escribe el importe.'
      : '${read ? '' : 'No he leído el importe: escríbelo. '}Leído del ticket: '
        '${fields.join(', ')}. Revísalo antes de guardar.';
    return Padding(padding: const EdgeInsets.only(top: 6), child: Row(
      key: const Key('expense-ticket-read'), crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(read ? Icons.document_scanner_outlined : Icons.error_outline, size: 18,
          color: read ? colors.finance : colors.pending),
        const SizedBox(width: 6), Expanded(child: Text(text, style: style)),
      ]));
  }

  Future<void> _save() async {
    if (_busy) { return; }
    final minor = parseRateMinor(_amount.text);
    if (minor == null || minor <= 0) {
      setState(() => _amountError = 'Indica un importe mayor que cero, con hasta 2 decimales.');
      _focus.requestFocus(); return;
    }
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _saving = true; _error = null; _amountError = null; });
    try {
      final receipt = _receipt;
      if (receipt != null) { await widget.documents.verify(receipt); }
      await widget.store.addExpense(WorkExpense(id: _id, minor: minor, category: _category,
        date: _date, note: _note.text.trim(), receipt: receipt, vatRate: _vatRate));
      _committed = true;
      if (!mounted) { return; }
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.pop(context, true);
      messenger?.showSnackBar(const SnackBar(content: Text('He guardado tu gasto.')));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo guardar el gasto. He conservado los datos para reintentar.');
      } else if (_receipt case final receipt?) {
        _discard(receipt);
      }
    } finally {
      if (mounted) { setState(() { _busy = false; _saving = false; }); }
    }
  }
  Future<void> _pickDate() async {
    if (_busy) { return; }
    final date = await showDatePicker(context: context, initialDate: _date,
      firstDate: DateTime(2000), lastDate: DateTime.now());
    if (date != null && mounted) { setState(() => _date = date); }
  }
  @override
  Widget build(BuildContext context) {
    final palette = RiderBizPalette.of(context);
    final colors = RiderBizColors.of(context);
    final today = DateUtils.dateOnly(DateTime.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final heading = Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700);
    return PopScope(canPop: !_busy, child: Scaffold(
      key: const Key('expense-editor'),
      appBar: AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context), actions: [const RiderBizMoreMenu()], title: RiderBizHeaderLogo(backgroundColor: Theme.of(context).colorScheme.surface)),
      body: ListView(key: const Key('expense-form'), padding: EdgeInsets.fromLTRB(12, 6, 12, RiderBizActionSpacing.bottom(context, fallback: 8, includeSystemPadding: true)), children: [
        Text('Añadir gasto', style: Theme.of(context).textTheme.headlineSmall),
        const Text('Regístralo y sigue con tu jornada.'),
        const SizedBox(height: 10),
        Row(children: [const Icon(Icons.person_outline, size: 20), const SizedBox(width: 6),
          Expanded(child: Text('Cuenta: ${widget.store.name}'))]),
        const SizedBox(height: 10),
        _ExpensePanel(finance: true, focused: _focus.hasFocus, child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Scan from here: the amount, IVA, date and category fill in at
            // once (Danny, 05-12-2026). The PDF goes to «Justificante».
            Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('Importe total (€)', style: heading),
              if (widget.documents.available) TextButton.icon(key: const Key('expense-scan-top'),
                onPressed: _busy ? null : () => _acquire(true),
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                icon: const Icon(Icons.document_scanner_outlined, size: 18),
                label: const Text('Escanear ticket')),
            ]),
            TextField(key: const Key('expense-amount'), enabled: !_busy, focusNode: _focus,
              controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: colors.finance),
              decoration: InputDecoration(hintText: '0,00', suffixText: '€', errorText: _amountError,
                border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                filled: false),
              onChanged: (_) => setState(() => _amountError = null)),
            _vatLine(context),
            _readLine(context),
            const SizedBox(height: 8),
            Text('IVA del ticket', style: heading),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final rate in [...VatEstimate.expenseRates, null])
                ChoiceChip(
                  key: ValueKey('expense-vat-${rate ?? 'unknown'}'),
                  label: Text(rate == null ? 'No sé' : '$rate %'),
                  selected: _vatRate == rate,
                  showCheckmark: false,
                  selectedColor: colors.finance.withValues(alpha: .18),
                  side: BorderSide(color: _vatRate == rate ? colors.finance : Theme.of(context).colorScheme.outlineVariant),
                  labelStyle: TextStyle(fontWeight: _vatRate == rate ? FontWeight.w700 : FontWeight.w500,
                    color: _vatRate == rate ? colors.finance : palette.foreground),
                  onSelected: _busy ? null : (_) => setState(() => _vatRate = rate),
                ),
            ]),
          ])),
        _ExpensePanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Categoría', style: heading), const SizedBox(height: 8),
          _categoryChoices(context, [for (final entry in const [
            ('Combustible', Icons.local_gas_station_outlined), ('Reparaciones', Icons.build_outlined), ('Otros gastos', Icons.payments_outlined),
          ]) Semantics(selected: _category == entry.$1, child: OutlinedButton(
            key: ValueKey('expense-category-${entry.$1}'), onPressed: _busy ? null : () => setState(() => _category = entry.$1),
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 12),
              backgroundColor: _category == entry.$1 ? colors.finance.withValues(alpha: .16) : null),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
              Icon(entry.$2, color: _category == entry.$1 ? colors.finance : palette.foreground),
              const SizedBox(height: 6), Text(entry.$1, textAlign: TextAlign.center, maxLines: 1, softWrap: false),
            ]))),
          ]),
        ])),
        _ExpensePanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Fecha del gasto', style: heading), Text(dayLabel(_date)), const SizedBox(height: 8),
          _choices(context, [
            OutlinedButton(key: const Key('expense-today'), onPressed: _busy ? null : () => setState(() => _date = today),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), backgroundColor: _date == today ? colors.finance.withValues(alpha: .16) : null), child: const Text('Hoy', maxLines: 1, softWrap: false)),
            OutlinedButton(key: const Key('expense-yesterday'), onPressed: _busy ? null : () => setState(() => _date = yesterday),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), backgroundColor: _date == yesterday ? colors.finance.withValues(alpha: .16) : null), child: const Text('Ayer', maxLines: 1, softWrap: false)),
            OutlinedButton(onPressed: _busy ? null : _pickDate, style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)), child: const Text('Cambiar', maxLines: 1, softWrap: false)),
          ]),
        ])),
        _ExpensePanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Justificante (opcional)', style: heading), const SizedBox(height: 8),
          _choices(context, [
            OutlinedButton.icon(key: const Key('expense-scan'), onPressed: _busy || !widget.documents.available ? null : () => _acquire(true),
              icon: const Icon(Icons.document_scanner_outlined), label: const Text('Hacer captura', textAlign: TextAlign.center)),
            OutlinedButton.icon(key: const Key('expense-import'), onPressed: _busy || !widget.documents.available ? null : () => _acquire(false),
              icon: const Icon(Icons.attach_file), label: const Text('Adjuntar PDF', textAlign: TextAlign.center)),
          ]),
          if (!widget.documents.available) const Text('Escaneo y PDF disponibles en Android.'),
          if (_receipt case final receipt?) ExpenseReceiptTile(receipt: receipt, documents: widget.documents,
            onRemove: _busy ? null : () { setState(() => _receipt = null); _discard(receipt); }),
          // Legal retention of the ticket (Danny, 05-12-2026).
          if (_receipt != null) _ReceiptWarning(date: _date),
          if (_busy && !_saving && !_reading) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Preparando justificante…')),
        ])),
        _ExpensePanel(compactBottom: true, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(key: const Key('expense-note'), enabled: !_busy,
          controller: _note, maxLength: 250, maxLines: 2,
          decoration: const InputDecoration(labelText: 'Observaciones (opcional)', hintText: 'Ej.: repostaje al iniciar la ruta.')),

        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!,
          key: const Key('expense-error'), style: TextStyle(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 4),
        FilledButton.icon(key: const Key('expense-save'), onPressed: _busy ? null : _save,
          icon: const Icon(Icons.check_circle_outline), label: Text(_saving && _busy ? 'Guardando…' : 'Guardar gasto')),
        ])),
      ]),
    ));
  }
  /// «IVA 21 % · 8,43 € · Sin IVA 40,17 €» under the amount, or how an
  /// expense with unknown IVA counts.
  Widget _vatLine(BuildContext context) {
    final minor = parseRateMinor(_amount.text);
    final style = Theme.of(context).textTheme.bodySmall;
    if (_vatRate == null) {
      return Text('Sin IVA indicado: cuenta el importe entero.', key: const Key('expense-vat-line'), style: style);
    }
    if (minor == null || minor <= 0) return const SizedBox.shrink();
    return Text('IVA ${_vatRate!} % · ${euro(VatEstimate.vat(minor, included: true, rate: _vatRate))} · '
        'Sin IVA ${euro(VatEstimate.base(minor, included: true, rate: _vatRate))}',
        key: const Key('expense-vat-line'), style: style);
  }
  Widget _categoryChoices(BuildContext context, List<Widget> children) => LayoutBuilder(
    builder: (context, bounds) {
      final style = Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 12);
      var widest = 0.0;
      for (final label in const ['Combustible', 'Reparaciones', 'Otros gastos']) {
        final painter = TextPainter(text: TextSpan(text: label, style: style),
          textDirection: Directionality.of(context), textScaler: MediaQuery.textScalerOf(context))..layout();
        if (painter.width > widest) { widest = painter.width; }
        painter.dispose();
      }
      // Keep every label intact; enlarged text uses full-width choices.
      final fits = (bounds.maxWidth - 16) / 3 >= widest + 12;
      if (!fits) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (index, child) in children.indexed) ...[if (index > 0) const SizedBox(height: 8), child],
        ]);
      }
      return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (index, child) in children.indexed) ...[if (index > 0) const SizedBox(width: 8), Expanded(child: child)],
      ]));
    });
  Widget _choices(BuildContext context, List<Widget> children) {
    if (MediaQuery.textScalerOf(context).scale(14) > 21) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (index, child) in children.indexed) ...[if (index > 0) const SizedBox(height: 8), child],
      ]);
    }
    return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (index, child) in children.indexed) ...[if (index > 0) const SizedBox(width: 8), Expanded(child: child)],
    ]));
  }
}

class _ExpensePanel extends StatelessWidget {
  const _ExpensePanel({required this.child, this.finance = false, this.focused = false, this.compactBottom = false});
  final Widget child;
  final bool finance, focused, compactBottom;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(12, 12, 12, compactBottom ? 4 : 12), margin: EdgeInsets.only(bottom: compactBottom ? 0 : 8),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
      gradient: finance ? RiderBizGradients.finance(RiderBizPalette.of(context)) : RiderBizGradients.panel(RiderBizPalette.of(context)),
      border: Border.all(color: focused ? RiderBizColors.of(context).finance : Theme.of(context).dividerColor, width: focused ? 2 : 1)),
    child: Material(color: Colors.transparent, child: child));
}

/// Highlighted warning under the ticket photo (Danny, 05-12-2026).
class _ReceiptWarning extends StatelessWidget {
  const _ReceiptWarning({required this.date});
  final DateTime date;
  @override
  Widget build(BuildContext context) {
    final colors = RiderBizColors.of(context);
    final palette = RiderBizPalette.of(context);
    final text = Theme.of(context).textTheme.bodySmall!;
    return Semantics(container: true, label: ReceiptRetention.line(date), excludeSemantics: true,
      child: Container(key: const Key('expense-receipt-retention'),
        margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Color.alphaBlend(colors.pending.withValues(alpha: .18), palette.surface),
          border: Border.all(color: colors.pending, width: 1.5), borderRadius: BorderRadius.circular(10)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.warning_amber_rounded, color: colors.pending, size: 24), const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ReceiptRetention.title, style: text.copyWith(fontWeight: FontWeight.w700, fontSize: 14)),
            for (final line in ReceiptRetention.lines(date)) Padding(padding: const EdgeInsets.only(top: 4),
              child: Text(line, style: text)),
          ])),
        ])));
  }
}
