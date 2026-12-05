import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/navigation_app.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/navigation_launcher.dart';
import 'package:riderbiz_mobile/features/navigation_handoff/stop_arrival.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';

/// RB-NAV-001 (04-12-2026). Datos sintéticos: ninguna dirección real.
Map<String, dynamic> _job(String stop, String address, {
  double? lat, double? lon, bool verified = true, bool approximate = false,
  String status = 'pending', String? code,
}) => {
  'stop': stop, 'address': address, 'status': status,
  'lat': ?lat, 'lon': ?lon,
  'coordinatesVerified': verified,
  'positionApproximate': approximate,
  'stopCode': ?code,
};

class _Opener implements ExternalUrlOpener {
  _Opener(this.installed);
  final Set<String> installed;
  final opened = <Uri>[];
  @override
  Future<bool> open(Uri uri) async {
    if (!installed.contains(uri.scheme)) return false;
    opened.add(uri);
    return true;
  }
}

void main() {
  group('destino de «Navegar»', () {
    test('solo coordenadas verificadas; sin ellas no se navega', () {
      expect(navigationTargetFor([
        _job('s1', 'Calle Sintetica 3', lat: 42.8, lon: -1.6, verified: false),
      ]), isNull);
      expect(navigationTargetFor([_job('s1', 'Calle Sintetica 3')]), isNull);
      final target = navigationTargetFor([
        _job('s1', 'Calle Sintetica 3', lat: 42.81, lon: -1.61),
      ])!;
      expect(target.destination.latitude, 42.81);
      expect(target.approximate, isFalse);
    });

    test('grupo a pie: la coordenada del portal donde se aparca', () {
      final jobs = [
        _job('s1', 'Calle Sintetica 1', lat: 42.801, lon: -1.601),
        _job('s3', 'Calle Sintetica 3', lat: 42.803, lon: -1.603),
        _job('s5', 'Calle Sintetica 5', lat: 42.805, lon: -1.605),
      ];
      final target = navigationTargetFor(jobs, parkAtPortal: '3')!;
      expect(target.stop, 's3');
      expect(target.destination.latitude, 42.803);
    });

    test('posición aproximada: se navega, pero se marca', () {
      final target = navigationTargetFor([
        _job('s1', 'Calle Sintetica 3', lat: 42.81, lon: -1.61, approximate: true),
      ])!;
      expect(target.approximate, isTrue);
    });
  });

  group('enlace del navegador', () {
    const stop = RouteCoordinate(latitude: 42.8287, longitude: -1.6061);

    test('Google Maps por defecto, con solo coordenadas', () async {
      final opener = _Opener({'google.navigation', 'waze', 'https'});
      final result = await NavigationLauncher(
        opener: opener, platform: NavigationPlatform.android,
      ).navigateWithFallback(
        apps: const [NavigationApp.googleMaps, NavigationApp.waze],
        destination: stop,
      );
      expect(result.app, NavigationApp.googleMaps);
      expect(result.outcome, NavigationLaunchOutcome.openedNativeApp);
      expect(opener.opened.single.toString(),
          'google.navigation:q=42.828700,-1.606100&mode=d');
    });

    test('Waze si Google Maps no está instalado; web si ninguno', () async {
      final waze = _Opener({'waze', 'https'});
      final launcher = NavigationLauncher(
          opener: waze, platform: NavigationPlatform.android);
      final result = await launcher.navigateWithFallback(
        apps: const [NavigationApp.googleMaps, NavigationApp.waze],
        destination: stop,
      );
      expect(result.app, NavigationApp.waze);
      expect(waze.opened.single.scheme, 'waze');

      final web = _Opener({'https'});
      final fallback = await NavigationLauncher(
        opener: web, platform: NavigationPlatform.android,
      ).navigateWithFallback(
        apps: const [NavigationApp.googleMaps, NavigationApp.waze],
        destination: stop,
      );
      expect(fallback.outcome, NavigationLaunchOutcome.openedWebFallback);
      expect(web.opened.single.host, 'www.google.com');
    });

    test('ningún enlace lleva texto de dirección', () async {
      final opener = _Opener({'google.navigation', 'waze', 'https', 'comgooglemaps'});
      for (final platform in NavigationPlatform.values) {
        await NavigationLauncher(opener: opener, platform: platform)
            .navigateWithFallback(
              apps: const [NavigationApp.googleMaps, NavigationApp.waze],
              destination: stop,
            );
      }
      for (final link in opener.opened) {
        final text = Uri.decodeFull(link.toString());
        expect(text, isNot(contains('Calle')));
        expect(text, isNot(contains(' ')));
        expect(RegExp(r'[A-Za-z]{4,}').allMatches(link.query)
            .map((m) => m.group(0))
            .where((w) => !const {'mode', 'daddr', 'directionsmode', 'driving',
                'navigate', 'destination', 'travelmode', 'dir_action', 'api'}
                .contains(w)), isEmpty);
      }
    });
  });

  group('aviso de llegada', () {
    test('solo ID fijo y número de paquetes, sin datos personales', () {
      final jobs = [
        {..._job('s1', 'Calle Sintetica 3, 2B', code: 'A1-07'),
          'recipient': 'Nombre Sintetico', 'observations': 'Timbre roto'},
        {..._job('s1', 'Calle Sintetica 3, 2B', code: 'A1-07'),
          'recipient': 'Nombre Sintetico'},
        _job('s1', 'Calle Sintetica 3, 2B', code: 'A1-07', status: 'delivered'),
      ];
      final notice = ArrivalNotice.of('s1', jobs)!;
      expect(notice.title, 'Has llegado a la parada A1-07');
      expect(notice.body, '2 paquetes');
      final shown = '${notice.title} ${notice.body}';
      for (final private in ['Calle', 'Sintetica', '2B', 'Nombre', 'Timbre', 's1']) {
        expect(shown, isNot(contains(private)));
      }
      expect(ArrivalNotice.of('s1', [jobs.last]), isNull);
    });

    test('un grupo a pie dice dónde aparcar, solo con números de portal', () {
      final jobs = [
        for (final n in [1, 3, 5])
          _job('ADDRESS:ES:31610:villava:ULZAMA|$n', 'Calle Ulzama $n', code: 'A1-07'),
      ];
      final notice = ArrivalNotice.of(jobs.first['stop'] as String, jobs)!;
      expect(notice.body, '3 paquetes · Aparca cerca del 3 · A pie: 1 · 3 · 5');
      expect('${notice.title} ${notice.body}', isNot(contains('Ulzama')));
      // Two streets are not a group on foot.
      final apart = [jobs.first, _job('ADDRESS:ES:31610:villava:MAYOR|40', 'Calle Mayor 40', code: 'A1-08')];
      expect(ArrivalNotice.of(jobs.first['stop'] as String, apart)!.body, '2 paquetes');
    });

    test('una sola notificación por parada', () {
      final gate = ArrivalNoticeGate();
      expect(gate.claim('s1'), isTrue);
      expect(gate.claim('s1'), isFalse);
      expect(gate.claim('s1'), isFalse);
      expect(gate.claim('s2'), isTrue);
    });

    test('tocar el aviso abre su parada; confirmar lo retira', () {
      final gate = ArrivalNoticeGate();
      final notice = ArrivalNotice.of('s1', [_job('s1', 'x 1', code: 'A1-01')])!;
      gate.claim('s1');
      gate.shown(notice);
      expect(gate.stopOf(notice.id), 's1');
      expect(gate.takeShownFor({'s1'}), [notice.id]);
      expect(gate.stopOf(notice.id), isNull);
      expect(gate.takeShownFor({'s1'}), isEmpty);
    });

    test('el id del aviso es estable y no depende del texto mostrado', () {
      expect(ArrivalNotice.notificationIdFor('s1'),
          ArrivalNotice.notificationIdFor('s1'));
      expect(ArrivalNotice.notificationIdFor('s1'),
          isNot(ArrivalNotice.notificationIdFor('s2')));
      expect(ArrivalNotice.notificationIdFor('s1'), greaterThan(1));
    });
  });
}
