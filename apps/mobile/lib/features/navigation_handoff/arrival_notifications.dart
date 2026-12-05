import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'stop_arrival.dart';

/// Superficie del aviso de llegada (RB-NAV-001, 04-12-2026). Interfaz propia
/// para sustituirla en pruebas sin canal de plataforma.
abstract interface class ArrivalNotifications {
  /// Prepara el canal y pide el permiso de avisos (Android 13+ e iOS). Se
  /// llama la primera vez que el repartidor pulsa «Empezar reparto» o
  /// «Navegar», nunca al abrir la app. [onTap] recibe el id del aviso tocado.
  Future<void> prepare(void Function(int id) onTap);

  Future<void> show(ArrivalNotice notice);

  Future<void> dismiss(int id);
}

/// Aviso local sin botones: tocarlo trae RiderBiz al frente y abre la parada.
/// La entrega se confirma siempre dentro de la app («Confirmar N entregas»).
class LocalArrivalNotifications implements ArrivalNotifications {
  LocalArrivalNotifications({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _channelId = 'riderbiz_arrival';
  static const _channelName = 'Llegada a la parada';
  /// Mismo recurso que el aviso «Ruta en curso»; se conserva con
  /// res/raw/riderbiz_keep.xml para que R8 no lo elimine.
  static const smallIcon = 'riderbiz_icon_monochrome';

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _ready;

  @override
  Future<void> prepare(void Function(int id) onTap) =>
      _ready ??= _prepare(onTap);

  Future<void> _prepare(void Function(int id) onTap) async {
    const android = AndroidInitializationSettings(smallIcon);
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (response) {
        final id = response.id;
        if (id != null) onTap(id);
      },
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, sound: true);
  }

  @override
  Future<void> show(ArrivalNotice notice) => _plugin.show(
    notice.id,
    notice.title,
    notice.body,
    const NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'Aviso al llegar a la parada en curso.',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.navigation,
        // Sin datos personales: se puede mostrar entero en el bloqueo.
        visibility: NotificationVisibility.public,
        icon: smallIcon,
        autoCancel: true,
        onlyAlertOnce: true,
      ),
      iOS: DarwinNotificationDetails(
        interruptionLevel: InterruptionLevel.active,
      ),
    ),
    // Sin carga útil: la parada se busca en memoria por el id del aviso.
  );

  @override
  Future<void> dismiss(int id) => _plugin.cancel(id);
}
