import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/label_ocr/container_change_panel.dart';
import 'package:riderbiz_mobile/real_label_probe_main.dart' show containerQuestionDue;

// Danny, 24/11/2026: after 90 s without saving, one tap keeps the operator or
// picks the next container's; most used first, current one left out.
void main() {
  const ops = [(id: 'g', name: 'GLS'), (id: 'c', name: 'Correos Express'), (id: 'a', name: 'Amazon')];
  test('most used operators first, current left out', () {
    final list = ContainerChangePanel.ordered(ops, 'c', {'a': 5, 'g': 1});
    expect(list.map((o) => o.id), ['a', 'g']);
  });
  testWidgets('one tap keeps or changes the operator', (tester) async {
    var kept = false;
    String? chosen;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ContainerChangePanel(
      current: 'Correos Express', others: ContainerChangePanel.ordered(ops, 'c', const {}),
      onKeep: () => kept = true, onSelect: (id) => chosen = id))));
    expect(find.text('¿Sigues con Correos Express?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('container-keep')));
    expect(kept, isTrue);
    await tester.tap(find.byKey(const ValueKey('container-operator-g')));
    expect(chosen, 'g');
  });
  test('90 s on the wall clock, also while minimized (25/11/2026)', () {
    final saved = DateTime(2026, 11, 25, 7, 0, 0);
    expect(containerQuestionDue(saved, saved.add(const Duration(seconds: 89))), isFalse);
    // Rider spent 2 minutes in the operator's app: due as soon as RiderBiz returns.
    expect(containerQuestionDue(saved, saved.add(const Duration(minutes: 2))), isTrue);
    expect(containerQuestionDue(null, saved), isFalse);
  });
}
