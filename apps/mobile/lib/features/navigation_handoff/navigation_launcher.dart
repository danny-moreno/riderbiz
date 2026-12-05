import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../route_optimization/route_optimization_models.dart';
import 'navigation_app.dart';
import 'navigation_link_builder.dart';

/// Abre un enlace fuera de RiderBiz. Interfaz propia para poder sustituirla
/// en pruebas sin depender del canal de plataforma.
abstract interface class ExternalUrlOpener {
  /// Devuelve `true` si el sistema abrió el enlace en otra app.
  Future<bool> open(Uri uri);
}

class UrlLauncherOpener implements ExternalUrlOpener {
  const UrlLauncherOpener();

  @override
  Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on PlatformException {
      // Sin app que atienda el esquema: se probará el siguiente enlace.
      return false;
    }
  }
}

enum NavigationLaunchOutcome {
  /// Se abrió la app nativa del navegador.
  openedNativeApp,

  /// La app no está instalada; se abrió el enlace web de respaldo.
  openedWebFallback,

  /// No se pudo abrir nada.
  failed,
}

class NavigationLauncher {
  const NavigationLauncher({
    required this.opener,
    required this.platform,
    this.linkBuilder = const NavigationLinkBuilder(),
  });

  final ExternalUrlOpener opener;
  final NavigationPlatform platform;
  final NavigationLinkBuilder linkBuilder;

  Future<NavigationLaunchOutcome> navigateTo({
    required NavigationApp app,
    required RouteCoordinate destination,
  }) async {
    final links = linkBuilder.candidates(
      app: app,
      destination: destination,
      platform: platform,
    );

    for (var index = 0; index < links.length; index++) {
      if (await opener.open(links[index])) {
        return index == links.length - 1
            ? NavigationLaunchOutcome.openedWebFallback
            : NavigationLaunchOutcome.openedNativeApp;
      }
    }
    return NavigationLaunchOutcome.failed;
  }

  /// RB-NAV-001 (aprobado por Danny, 04-12-2026): un toque, sin diálogos.
  /// Prueba la app nativa de cada navegador de [apps] en orden (Google Maps y,
  /// si no está instalado, Waze) y, si ninguna abre, el enlace web del
  /// primero.
  Future<({NavigationApp app, NavigationLaunchOutcome outcome})> navigateWithFallback({
    required List<NavigationApp> apps,
    required RouteCoordinate destination,
  }) async {
    assert(apps.isNotEmpty);
    for (final app in apps) {
      final links = linkBuilder.candidates(
          app: app, destination: destination, platform: platform);
      for (final link in links.take(links.length - 1)) {
        if (await opener.open(link)) {
          return (app: app, outcome: NavigationLaunchOutcome.openedNativeApp);
        }
      }
    }
    final web = linkBuilder.candidates(
        app: apps.first, destination: destination, platform: platform).last;
    return (
      app: apps.first,
      outcome: await opener.open(web)
          ? NavigationLaunchOutcome.openedWebFallback
          : NavigationLaunchOutcome.failed,
    );
  }
}
