import 'package:flutter/material.dart';

/// The operator question when the reader is in doubt (Danny, 02/12/2026):
/// the most likely operator as one big button, the doubt said plainly, and
/// every other operator one tap away.
class LikelyOperatorDialog extends StatefulWidget {
  const LikelyOperatorDialog({super.key, required this.likely, required this.others,
      required this.onPick, required this.onBack});
  final ({String id, String name}) likely;
  final List<({String id, String name})> others;
  final void Function(({String id, String name})) onPick;
  final VoidCallback onBack;

  @override
  State<LikelyOperatorDialog> createState() => _LikelyOperatorDialogState();
}

class _LikelyOperatorDialogState extends State<LikelyOperatorDialog> {
  bool _showOthers = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('confirm-chosen-operator'),
      title: const Text('No veo bien el operador'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('¿Es de este operador?'),
        const SizedBox(height: 12),
        FilledButton(
          key: Key('chosen-operator-${widget.likely.id}'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: () => widget.onPick(widget.likely),
          child: Text(widget.likely.name, style: const TextStyle(fontSize: 18)),
        ),
        if (_showOthers)
          for (final o in widget.others)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton(
                key: Key('chosen-operator-${o.id}'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                onPressed: () => widget.onPick(o),
                child: Text(o.name),
              ),
            ),
      ]),
      actions: [
        if (!_showOthers && widget.others.isNotEmpty)
          TextButton(key: const Key('other-operator'), onPressed: () => setState(() => _showOthers = true),
              child: const Text('Otro operador')),
        TextButton(onPressed: widget.onBack, child: const Text('Volver al escáner')),
      ],
    );
  }
}
