# RB-NAV-001 · Paso a Google Maps o Waze y aviso de llegada

## Estado

Código propuesto. **No compilado ni probado todavía**: se escribió en un entorno sin Flutter y sin acceso a pub.dev. Antes de fusionar hay que ejecutar `flutter pub get`, `flutter analyze`, `flutter test` y la validación manual en la Samsung SM-G973F (RF8M204LPGA).

Relacionado con ADR-008 (voz, manos libres y ejecución en segundo plano) y ADR-009 (convivencia con aplicaciones de operadores), ambos PLANIFICADOS. Este documento no crea ni sustituye esos ADR.

## Comportamiento

1. RiderBiz ya tiene la ruta ordenada (VROOM u orden habitual).
2. El repartidor pulsa «Navegar» en RiderBiz. La app:
   - empieza a leer la ubicación (con RiderBiz en primer plano);
   - abre Google Maps, Waze o Apple Maps con **una sola parada** y por **coordenadas**, nunca con el texto de la dirección.
3. Cuando lleva dos lecturas seguidas a menos de 50 m de la parada, con precisión mejor de 60 m, RiderBiz avisa:
   - Android: notificación con «Entregado / Ausente». La burbuja flotante existente debe implementar `ArrivalPresenter` para resaltarse al mismo tiempo.
   - iOS: notificación «urgente» con los mismos botones.
4. El botón abre RiderBiz en primer plano, se guarda el resultado y la parada siguiente queda vigilada. **No se abre el navegador solo**: el repartidor vuelve a pulsar «Navegar».
5. Al terminar la última parada se deja de leer la ubicación y desaparece la notificación «Ruta en curso».

Si el GPS falla, la navegación sigue en Maps o Waze y la parada se puede marcar a mano en RiderBiz.

## Archivos

`apps/mobile/lib/features/navigation_handoff/`

| Archivo | Función |
|---|---|
| `navigation_app.dart` | Navegadores admitidos y clave estable para la preferencia. |
| `navigation_link_builder.dart` | Enlaces directos por plataforma, con respaldo web. Lógica pura. |
| `navigation_launcher.dart` | Prueba los enlaces en orden con `url_launcher`. |
| `navigation_preference_store.dart` | Navegador elegido en Ajustes (SharedPreferencesAsync). |
| `arrival_detector.dart` | Radio de llegada, filtro de precisión e histéresis. Lógica pura. |
| `route_location_source.dart` | Posiciones con `geolocator`: servicio en primer plano en Android y «Mientras se usa» en iOS. |
| `arrival_presenter.dart` | Interfaz del aviso (notificación, burbuja) y texto sin datos personales. |
| `notification_arrival_presenter.dart` | Aviso con `flutter_local_notifications`. |
| `navigation_session_controller.dart` | Flujo completo: navegar, llegar, marcar y pasar a la siguiente. |

Pruebas en `apps/mobile/test/features/navigation_handoff/` (enlaces, detector y controlador con dobles de prueba).

## Permisos y tiendas

### Android (Google Play)

- `FOREGROUND_SERVICE` y `FOREGROUND_SERVICE_LOCATION`: el servicio de tipo `location` lo crea `geolocator` con la notificación fija «Ruta en curso».
- `POST_NOTIFICATIONS` (Android 13+).
- **No** se declara `ACCESS_BACKGROUND_LOCATION`. Al iniciarse con la app delante, Android lo trata como uso en primer plano.
- Play Console: declarar el servicio en primer plano de tipo ubicación, explicar el uso y subir un vídeo corto (pulsar «Navegar», abrir Maps, aviso al llegar).
- `<queries>` para los esquemas `google.navigation`, `waze` y `https` (visibilidad de paquetes, Android 11+).
- Desugaring de librerías activado en Gradle, requerido por `flutter_local_notifications`.

### iOS (App Store)

- Solo permiso «Mientras se usa» (`NSLocationWhenInUseUsageDescription`, texto actualizado). No se pide «Siempre».
- `UIBackgroundModes` → `location`. La escucha empieza en primer plano; iOS muestra el indicador azul.
- `LSApplicationQueriesSchemes` → `comgooglemaps`, `waze`.
- Pendiente en Xcode: entitlement `com.apple.developer.usernotifications.time-sensitive` para los avisos urgentes. Sin él, el aviso llega como normal.
- En la revisión, explicar en las notas para Apple que la ubicación se usa solo con la ruta en curso.

## Privacidad (ADR-003)

- Las posiciones del repartidor solo viven en memoria para calcular la distancia; no se guardan.
- A Maps y Waze solo se envían las coordenadas de la parada.
- El aviso puede verse en la pantalla de bloqueo, por eso solo dice «Has llegado a la parada N» y el número de paquetes: ni dirección ni destinatario.

## Dependencias nuevas

- `url_launcher: ^6.3.2`
- `flutter_local_notifications: ^19.4.2` (API comprobada para la serie 19; revisar si se sube a la 20).

`pubspec.lock` no está actualizado: ejecutar `flutter pub get` y confirmar el lock, porque la CI usa `--enforce-lockfile`.

## Pendiente

1. `flutter pub get`, `flutter analyze` y `flutter test`.
2. Conectar la burbuja existente como `ArrivalPresenter` y unirla con `CompositeArrivalPresenter`.
3. Conectar `NavigationSessionController.outcomes` con el guardado de la jornada (`daily_session`) y decidir cómo se registra «Ausente» (reintento).
4. Selector de navegador en Ajustes usando `NavigationPreferenceStore`.
5. Validación manual en la Samsung: Maps y Waze delante, pantalla apagada, cobertura débil, cierre desde recientes.
6. Probar en iPhone con TestFlight.
7. Ajustar el radio de 50 m con repartos reales (portales cercanos, urbanizaciones).

## Límites

No valida consumo de batería en una jornada completa, comportamiento con el ahorro de batería agresivo de algunos fabricantes ni la detección en garajes o túneles.

## Integración en el reparto (aprobada 04-12-2026)

Danny aprobó el 04-12-2026 integrar «Navegar» en el reparto real (`lib/main.dart`) con la variante «el aviso abre la parada», y después la apertura automática de la siguiente parada. **Esta sección sustituye al punto 4 del comportamiento original** («No se abre el navegador solo») y deja sin uso, en el reparto, `ArrivalDetector`, `NavigationSessionController`, los botones «Entregado / Ausente» del aviso y la preferencia de navegador.

### Flujo

1. Al aceptar la optimización (o elegir el orden habitual) **no se abre Maps**: el repartidor suele estar aún cargando la furgoneta (06:00-09:00).
2. En la pantalla de reparto, la cabecera de la próxima parada muestra **«Empezar reparto»** mientras no se haya navegado en la jornada. Un toque:
   - pide una sola vez el permiso de avisos (Android 13+ e iOS);
   - arranca el GPS en primer plano (Android: servicio de tipo `location` con la notificación fija «Ruta en curso», sin dirección; iOS: «Mientras se usa», sin «Siempre»);
   - abre Google Maps con la primera parada. Si Maps no está instalado, Waze; si ninguno, el enlace web de Google Maps.
   Después el botón dice **«Navegar»** y abre la parada en curso.
3. Destino: solo coordenadas, nunca el texto de la dirección. Con grupo a pie, la coordenada del portal donde se aparca. Si la posición es aproximada (solo la calle), el botón funciona igual pero lleva al lado la línea «Posición aproximada». Sin coordenadas no hay botón.
4. **Aviso que abre la parada**: con RiderBiz detrás de Maps, cuando la regla de llegada existente (`stopAtLocation`, 50 m, precisión ≤ 50 m, lectura de menos de 30 s) devuelve la parada en curso o la de destino de «Navegar», sale **una** notificación «Has llegado a la parada {ID fijo}» · «{N} paquetes». Sin calle, nombre, piso ni botones. Al tocarla RiderBiz vuelve al frente con la parada abierta y «Confirmar N entregas». Al resolver la parada se retira. No se repite para la misma parada en la jornada.
5. **Apertura automática tras resolver la parada**: cuando se resuelve el último paquete pendiente de la parada en curso (con «Confirmar N entregas» o con Entregado / No entregado en cada tarjeta), aparece 1,5 s la franja «Siguiente: {ID} · Cancelar» y luego se abre Maps con la siguiente parada. «Cancelar» deja al repartidor en RiderBiz con «Navegar». No hay apertura automática si quedan paquetes en la parada (o en su grupo a pie), tras un «Reintentar» desde pendientes, al cerrar la jornada, si ya no quedan paradas (se muestra el cierre como antes) ni si en la jornada no se pulsó «Empezar reparto».
6. Al volver a preparación o cerrar la jornada se detiene el GPS en primer plano, se retiran los avisos y el botón vuelve a «Empezar reparto».

### Privacidad y diagnóstico

- No se guardan posiciones. La parada de cada aviso solo vive en memoria; la notificación no lleva carga útil.
- `REAL_FLOW` solo con metadatos: `stage=navigate app=google_maps result=openedNativeApp approximate=false first=true`, `stage=arrival_notice packages=N`, `stage=arrival_open`, `stage=auto_navigate result=opened|cancelled`.

### Archivos en el reparto

| Archivo | Función |
|---|---|
| `navigation_handoff/navigation_app.dart`, `navigation_link_builder.dart` | Traídos de `test/rb-nav-001` sin cambios. |
| `navigation_handoff/navigation_launcher.dart` | Añade `navigateWithFallback` (Maps → Waze → web). |
| `navigation_handoff/stop_arrival.dart` | Destino de «Navegar», texto del aviso y regla «una notificación por parada». Lógica pura. |
| `navigation_handoff/arrival_notifications.dart` | Aviso local sin botones (`flutter_local_notifications`). |
| `workspace/next_stop_sheet.dart` | Botón «Empezar reparto» / «Navegar» y línea «Posición aproximada». |
| `workspace/workday_screen.dart` | GPS en primer plano, aviso, apertura de la parada y apertura automática. |
| `android/app/src/main/res/raw/riderbiz_keep.xml` | Conserva el icono de los avisos en la build release. |

### Pendiente de validar en la Samsung

Una sola instalación: «Empezar reparto» con Maps y con Waze, aviso con la pantalla bloqueada, toque en el aviso, franja de 1,5 s y «Cancelar», y que la notificación «Ruta en curso» desaparece al cerrar la jornada.
