import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart';
import 'package:riderbiz_mobile/features/account/account_administration_screen.dart';
import 'package:riderbiz_mobile/features/team/team_screen.dart';

void main() {
  testWidgets('basic account offers join team without editing owner tariffs', (
    tester,
  ) async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      MaterialApp(
        home: AccountAdministrationScreen(
          database: db,
          presentation: AccountPresentation.employee,
        ),
      ),
    );
    expect(find.text('Operadores y tarifas'), findsNothing);
    await tester.tap(find.text('Unirse al equipo'));
    await tester.pumpAndSettle();
    expect(find.text('Generar mi QR'), findsOneWidget);
    expect(find.text('Agregar trabajador'), findsNothing);
  });
}
