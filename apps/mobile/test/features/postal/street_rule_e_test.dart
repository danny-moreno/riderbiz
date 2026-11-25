import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/postal/street_rule_e.dart';
import 'package:riderbiz_mobile/features/postal/street_types.dart';

void main() {
  test('the street-type table is exactly the study list (301 forms, 32 ambiguous)', () {
    final rows = File('tool/street_types/abreviaturas_tipo_via_etiqueta_v3.csv').readAsLinesSync()
        .skip(1).where((l) => l.trim().isNotEmpty).map((l) => l.split(';')).toList();
    expect(streetTypeForms.length, rows.length);
    for (final r in rows) {
      final form = streetTypeForms[r[0]];
      expect(form, isNotNull, reason: r[0]);
      expect(form!.group, r[1], reason: r[0]);
      expect(form.after, r[2] == 'después', reason: r[0]);
      expect(form.ambiguous, r[4] == 'sí', reason: r[0]);
    }
    expect(streetTypeForms.values.where((f) => f.ambiguous).length, 32);
  });

  test('the street type is optional and separated from the name', () {
    expect(splitStreetType('C. Mayor').name, 'MAYOR');
    expect(splitStreetType('C/Mayor').name, 'MAYOR');
    expect(splitStreetType('Calle Mayor').group, 'CALLE');
    expect(splitStreetType('Mayor').group, isNull);
    expect(splitStreetType('Avd. de la Paz').group, isNotNull);
  });

  test('rule E accepts one or two misread letters only with a clear margin', () {
    const streets = ['Calle Mayor', 'Calle Ulzama', 'Calle Nueva'];
    expect(ruleEChoose('Calle Mayr', streets).street, 'Calle Mayor');
    expect(ruleEChoose('C. Ulzma', streets).street, 'Calle Ulzama');
    expect(ruleEChoose('Mayor', streets).street, 'Calle Mayor'); // label without type
    // Three letters off: notice.
    expect(ruleEChoose('Calle Mxyzw', streets).outcome, RuleEOutcome.tooFar);
  });

  test('an exact match does not win by itself: the margin is required', () {
    final r = ruleEChoose('Calle Rosal', ['Calle Rosal', 'Calle Rosas']);
    expect(r.street, isNull);
    expect(r.outcome, RuleEOutcome.noMargin);
  });

  test('the same name with another type: only an exactly read, non-ambiguous type breaks the tie', () {
    const streets = ['Calle Mayor', 'Plaza Mayor'];
    expect(ruleEChoose('Mayor', streets).outcome, RuleEOutcome.repeatedName);
    expect(ruleEChoose('Plaza Mayor', streets).street, 'Plaza Mayor');
  });

  test('bilingual names are compared language by language', () {
    expect(ruleEDistance('Kale Nagusia', 'Calle Mayor/Kale Nagusia'), 0);
    expect(ruleEChoose('Kale Nagusi', ['Calle Mayor/Kale Nagusia', 'Calle Nueva']).street, 'Calle Mayor/Kale Nagusia');
  });

  test('a reading with too few letters always goes to the notice', () {
    expect(ruleEChoose('C. Sl', ['Calle Sol', 'Calle Mar']).outcome, RuleEOutcome.lowConfidence);
  });

  test('one stop per portal: spacing, type and floor never split a stop', () {
    final key = canonicalStopStreet('Calle Ulzama 23, 1D');
    expect(canonicalStopStreet('C. ULZAMA 23 1D'), key);
    expect(canonicalStopStreet('Ulzama, nº23 2A'), key);
    expect(canonicalStopStreet('Calle Ulzama 9'), isNot(key));
  });
}
