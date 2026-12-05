import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/navigation_app.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/navigation_link_builder.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';

void main() {
  const builder = NavigationLinkBuilder();
  // Coordenada sintética en Villava (Navarra).
  const stop = RouteCoordinate(latitude: 42.8287, longitude: -1.6061);

  test('formatea siempre con punto decimal y seis decimales', () {
    expect(NavigationLinkBuilder.formatLatLng(stop), '42.828700,-1.606100');
  });

  test('Google Maps en Android abre la guía paso a paso y deja respaldo web', () {
    final links = builder.candidates(
      app: NavigationApp.googleMaps,
      destination: stop,
      platform: NavigationPlatform.android,
    );

    expect(links, hasLength(2));
    expect(links.first.toString(), 'google.navigation:q=42.828700,-1.606100&mode=d');
    expect(links.last.host, 'www.google.com');
    expect(links.last.queryParameters['destination'], '42.828700,-1.606100');
    expect(links.last.queryParameters['dir_action'], 'navigate');
  });

  test('Google Maps en iOS usa el esquema comgooglemaps', () {
    final links = builder.candidates(
      app: NavigationApp.googleMaps,
      destination: stop,
      platform: NavigationPlatform.ios,
    );

    expect(links.first.scheme, 'comgooglemaps');
    expect(links.first.toString(), contains('daddr=42.828700,-1.606100'));
  });

  test('Waze recibe un único destino con navegación inmediata', () {
    for (final platform in NavigationPlatform.values) {
      final links = builder.candidates(
        app: NavigationApp.waze,
        destination: stop,
        platform: platform,
      );

      expect(links.first.toString(), 'waze://?ll=42.828700,-1.606100&navigate=yes');
      expect(links.last.host, 'waze.com');
      expect(links.last.queryParameters['navigate'], 'yes');
    }
  });

  test('Apple Maps en Android recurre a Google Maps', () {
    final links = builder.candidates(
      app: NavigationApp.appleMaps,
      destination: stop,
      platform: NavigationPlatform.android,
    );

    expect(links.first.scheme, 'google.navigation');
  });

  test('ningún enlace contiene texto de dirección', () {
    for (final app in NavigationApp.values) {
      for (final platform in NavigationPlatform.values) {
        final links = builder.candidates(
          app: app,
          destination: stop,
          platform: platform,
        );
        for (final link in links) {
          expect(link.toString(), isNot(contains(' ')));
          expect(link.toString(), contains('42.828700'));
        }
      }
    }
  });

  test('la preferencia guardada se recupera por su clave estable', () {
    for (final app in NavigationApp.values) {
      expect(NavigationApp.fromStorageKey(app.storageKey), app);
    }
    expect(NavigationApp.fromStorageKey('desconocida'), isNull);
    expect(NavigationApp.fromStorageKey(null), isNull);
  });
}
