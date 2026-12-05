import '../route_optimization/route_optimization_models.dart';
import 'navigation_app.dart';

/// Construye los enlaces directos (deep links) que abren el navegador externo
/// con UNA parada como destino.
///
/// Decisiones:
/// - Se envían coordenadas, nunca el texto de la dirección: evita que el
///   navegador vuelva a geocodificar y coloque el portal en otro sitio, y no
///   saca la dirección del destinatario fuera de RiderBiz.
/// - Siempre una sola parada por enlace. Waze no admite paradas intermedias y
///   Google Maps en móvil solo admite unas pocas; ir parada a parada es lo
///   fiable.
/// - El primer enlace de la lista es el esquema nativo; el último es un enlace
///   web universal que sirve de respaldo si la app no está instalada.
class NavigationLinkBuilder {
  const NavigationLinkBuilder();

  List<Uri> candidates({
    required NavigationApp app,
    required RouteCoordinate destination,
    required NavigationPlatform platform,
  }) {
    final latLng = formatLatLng(destination);

    switch (app) {
      case NavigationApp.googleMaps:
        return [
          if (platform == NavigationPlatform.android)
            // Abre directamente la guía paso a paso en la app de Google Maps.
            Uri.parse('google.navigation:q=$latLng&mode=d'),
          if (platform == NavigationPlatform.ios)
            Uri.parse('comgooglemaps://?daddr=$latLng&directionsmode=driving'),
          Uri.https('www.google.com', '/maps/dir/', {
            'api': '1',
            'destination': latLng,
            'travelmode': 'driving',
            'dir_action': 'navigate',
          }),
        ];
      case NavigationApp.waze:
        return [
          Uri.parse('waze://?ll=$latLng&navigate=yes'),
          Uri.https('waze.com', '/ul', {'ll': latLng, 'navigate': 'yes'}),
        ];
      case NavigationApp.appleMaps:
        if (platform == NavigationPlatform.android) {
          // Apple Maps no existe en Android: se usa Google Maps.
          return candidates(
            app: NavigationApp.googleMaps,
            destination: destination,
            platform: platform,
          );
        }
        return [
          Uri.parse('maps://?daddr=$latLng&dirflg=d'),
          Uri.https('maps.apple.com', '/', {'daddr': latLng, 'dirflg': 'd'}),
        ];
    }
  }

  /// Formato independiente del idioma del teléfono: siempre punto decimal y
  /// seis decimales (unos 10 cm), suficiente para distinguir portales.
  static String formatLatLng(RouteCoordinate coordinate) {
    return '${coordinate.latitude.toStringAsFixed(6)},'
        '${coordinate.longitude.toStringAsFixed(6)}';
  }
}
