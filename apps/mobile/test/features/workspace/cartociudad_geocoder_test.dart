import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/cartociudad_geocoder.dart';
import 'package:riderbiz_mobile/features/workspace/stop_position_screen.dart';

// Shape of a public CartoCiudad answer (generic official address, no recipient data).
const _sample = '[{"type":"portal","address":"CALLE / KALEA MAYOR / NAGUSIA 1, Pamplona/Iruña",'
    '"postalCode":"31001","poblacion":"Pamplona/Iruña","muni":"Pamplona/Iruña","tip_via":"CALLE / KALEA",'
    '"lat":42.81824,"lng":-1.64524,"portalNumber":1,"noNumber":false}]';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('only street name, portal and postcode are sent', () {
    final uri = cartoCiudadQuery('Calle Mayor 1, 2º B', '31001');
    expect(uri.host, 'www.cartociudad.es');
    expect(uri.scheme, 'https');
    expect(uri.queryParameters, {'q': 'Calle Mayor 1', 'cod_postal_filter': '31001', 'limit': '5'});
  });

  test('bilingual official streets become one row per language', () {
    final rows = cartoCiudadRows(_sample);
    expect(rows.map((r) => r['road']), ['CALLE MAYOR', 'KALEA NAGUSIA']);
    expect(rows.first['house'], '1');
    expect(rows.first['cp'], '31001');
    expect(cartoCiudadRows('not json'), isEmpty);
  });

  test('the device map goes first; CartoCiudad gives the exact portal when the device map lacks it', () async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('riderbiz/stop-address');
    var device = <Map<String, Object>>[];
    messenger.setMockMethodCallHandler(channel, (_) async => device);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final sent = <Uri>[];
    cartoCiudadFetch = (uri) async { sent.add(uri); return _sample; };
    const text = (address: 'Calle Mayor 1, 2º B', cp: '31001', locality: 'Pamplona');
    final official = await locateWrittenStopDetailed(text, 'ES');
    expect(official?.source, 'cartociudad');
    expect(official?.approximate, isFalse);
    expect(official?.point.latitude, closeTo(42.818, .001));
    // An exact device result never calls the external service.
    sent.clear();
    device = [{'country': 'ES', 'cp': '31001', 'locality': 'Pamplona', 'road': 'Calle Mayor', 'house': '1',
      'lat': 42.8, 'lon': -1.6}];
    final local = await locateWrittenStopDetailed(text, 'ES');
    expect(local?.source, 'device');
    expect(sent, isEmpty);
    // Without network the service is skipped and nothing blocks.
    device = [];
    cartoCiudadFetch = (_) async => null;
    expect(await locateWrittenStopDetailed(text, 'ES'), isNull);
  });
}
