/// Navegador externo con el que el repartidor quiere conducir hasta cada
/// parada. RiderBiz no navega: entrega la parada al navegador elegido.
enum NavigationApp {
  googleMaps,
  waze,

  /// Solo tiene sentido en iOS; en Android se trata como Google Maps.
  appleMaps;

  String get label => switch (this) {
    NavigationApp.googleMaps => 'Google Maps',
    NavigationApp.waze => 'Waze',
    NavigationApp.appleMaps => 'Apple Maps',
  };

  /// Nombre estable para guardar la preferencia. No usar [name] directamente
  /// para que un cambio de nombre en el código no borre la preferencia.
  String get storageKey => switch (this) {
    NavigationApp.googleMaps => 'google_maps',
    NavigationApp.waze => 'waze',
    NavigationApp.appleMaps => 'apple_maps',
  };

  static NavigationApp? fromStorageKey(String? value) {
    for (final app in NavigationApp.values) {
      if (app.storageKey == value) {
        return app;
      }
    }
    return null;
  }
}

/// Plataforma de destino del enlace. Se pasa explícitamente para que la
/// construcción de enlaces sea pura y comprobable sin `dart:io`.
enum NavigationPlatform { android, ios }
