import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/cartociudad_geocoder.dart';
import 'package:riderbiz_mobile/features/workspace/stop_position_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final original = cartoCiudadFetch;
  tearDown(() => cartoCiudadFetch = original);

  test('a misread street offers the official street of the read postcode with the read portal', () async {
    cartoCiudadFetch = (uri) async => jsonEncode([
      {'type': 'portal', 'address': 'CALLE MAYOR 5, Villava/Atarrabia', 'tip_via': 'CALLE', 'portalNumber': 5,
        'postalCode': '31610', 'muni': 'Villava/Atarrabia', 'lat': 42.83, 'lng': -1.61},
    ]);
    final candidates = await findStopCandidates(
        (address: 'Calle Mayr 5, 1D', cp: '31610', locality: 'Villava'), 'ES');
    expect(candidates, isNotEmpty);
    expect(candidates.first.address.toUpperCase(), startsWith('CALLE MAYOR 5'));
  });

  test('the same address from two maps is shown once', () {
    final rows = [
      {'road': 'CALLE MAYOR', 'house': '5', 'cp': '31610', 'locality': 'Villava/Atarrabia', 'country': 'ES', 'lat': 42.83, 'lon': -1.61},
      {'road': 'Calle Mayor', 'house': '5', 'cp': '31610', 'locality': 'Villava', 'country': 'ES', 'lat': 42.83, 'lon': -1.61},
      {'road': 'Mayor', 'house': '5', 'cp': '31610', 'locality': 'Villava', 'country': 'ES', 'lat': 42.83, 'lon': -1.61},
    ];
    final candidates = nearestStopCandidates((address: 'Calle Mayr 5', cp: '31610', locality: 'Villava'), 'ES', rows);
    expect(candidates.length, 1);
    expect(candidates.single.address, 'Calle Mayor 5');
  });
}
