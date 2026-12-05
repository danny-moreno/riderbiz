// Danny, 02/12/2026: in doubt, only the most likely operator is offered.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/likely_operator.dart';
import 'package:riderbiz_mobile/features/label_ocr/likely_operator_dialog.dart';

void main() {
  const ops = [(id: 'a', name: 'Amazon'), (id: 'c', name: 'Correos Express'), (id: 'g', name: 'GLS')];

  test('what this label showed wins over the container being filled', () {
    expect(mostLikelyOperator(ops, seenOnLabel: {'correos_express': 1}, selectedId: 'a')!.id, 'c');
    expect(mostLikelyOperator(ops, seenOnLabel: {'gls': 3, 'correos_express': 1}, selectedId: 'a')!.id, 'g');
  });

  test('nothing seen: the container being filled, then the most used', () {
    expect(mostLikelyOperator(ops, selectedId: 'g')!.id, 'g');
    expect(mostLikelyOperator(ops, uses: {'c': 4, 'a': 1})!.id, 'c');
    expect(mostLikelyOperator(const []), isNull);
  });

  testWidgets('one operator offered; the others one tap away', (tester) async {
    ({String id, String name})? picked;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: LikelyOperatorDialog(
        likely: ops[1], others: [ops[0], ops[2]], onPick: (o) => picked = o, onBack: () {}))));
    expect(find.text('Correos Express'), findsOneWidget);
    expect(find.text('Amazon'), findsNothing);
    expect(find.text('No veo bien el operador'), findsOneWidget);
    await tester.tap(find.byKey(const Key('other-operator')));
    await tester.pump();
    await tester.tap(find.text('GLS'));
    expect(picked?.id, 'g');
  });
}
