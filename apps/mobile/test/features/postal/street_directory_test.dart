import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/postal/street_directory.dart';

// Danny, 01/12/2026: street and portal confirm the address against the
// streets of the rider's zones (CartoCiudad, CC BY 4.0). Public street data
// only; no label data.
void main() {
  final dir = StreetDirectory.parse(File('assets/geo/callejero_31.json').readAsStringSync());
  test('a street and portal found in a single zone gives its postcode', () {
    expect(dir.postcodesFor('Calle Mayor 12', ['31600']), ['31600']);
    expect(dir.postcodesFor('C/ Mayor, 12, 1D', ['31600', '31999']), ['31600']);
  });
  test('the same street in several zones gives all of them (one-tap question)', () {
    final cps = dir.postcodesFor('Calle Mayor 12', ['31600', '31610', '31001']);
    expect(cps.length, greaterThan(1));
  });
  test('no portal, or a street outside the zones: nothing', () {
    expect(dir.postcodesFor('Calle Mayor', ['31600']), isEmpty);
    expect(dir.postcodesFor('Calle Inventada Prueba 3', ['31600']), isEmpty);
  });
  test('rule E on the offline list: one misread letter finds the street at once (02/12/2026)', () {
    expect(dir.ruleEStreet('Calle Mayor 12', '31600'), isNotNull);
    expect(dir.ruleEStreet('Calle Mayqr 12', '31600'), dir.ruleEStreet('Calle Mayor 12', '31600'));
    expect(dir.ruleEStreet('Calle Inventada Prueba 3', '31600'), isNull);
    expect(dir.ruleEStreet('Calle Mayor', '31600'), isNull);
  });
}
