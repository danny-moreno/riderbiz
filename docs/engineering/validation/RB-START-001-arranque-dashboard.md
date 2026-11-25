# RB-START-001 · Arranque y entrada al Dashboard

Fecha: 2026-11-02. Base de trabajo: commit `165e0a8966f575e5092e7902306f6a4d4975e8de`.

El arranque disponible no mostraba una transición: `main.dart` seleccionaba
directamente Dashboard o validación. Las maquetas de configuración y el código
Flutter del repositorio son implementaciones distintas. Los entrypoints OCR
también omiten `main.dart`; ejecutar uno de ellos no comprueba este arranque.

Esta revisión incorpora una superficie de carga al inicio normal con Dashboard
como destino predeterminado (`APPROVED_UI=true`). `APPROVED_UI=false` conserva
la entrada de validación. El Dashboard existente carga sus datos fuera de vista
y comunica éxito/error. Se revela cuando los datos están preparados y han
transcurrido 2,4 segundos desde el primer frame de carga. El temporizador solo
no autoriza entrar. A los 20 segundos sin respuesta se ofrece reintentar.
Error o reintento no borran paquetes. Respuestas antiguas y callbacks posteriores
al cierre se ignoran. Reducir movimiento evita animación continua.

## Pendiente RB-AUTH-LOCAL-001

Configurar acceso con **contraseña y huella digital**, autenticación al abrir la
app y gestión en **Administrar cuenta**. Esta instrucción del 02/11/2026
sustituye las modalidades anteriores del pendiente. El Dashboard muestra un
recordatorio explícito: no implementa ni activa autenticación. Quedan por conectar
sesión real, recuperación, revocación/cambio de cuenta y huella compatible.
La contraseña será la alternativa; no aceptar rostro, PIN o patrón mediante
un fallback biométrico genérico. No guardar contraseñas ni plantillas biométricas
en preferencias/SQLite. La huella local no sustituye la sesión ni la autorización
en servidor. Véase RB-ACCOUNT-001 para el alcance implementado y pendiente.

## Alcance de la comprobación

La referencia de navegador conserva el Dashboard aprobado y comprueba apertura,
reapertura y pasos 8–10. El Dashboard Flutter del repositorio es la versión de
validación existente, no una conversión completa de esa maqueta. Los pasos 1–10,
la suscripción, la personalización completa y las 50 operaciones de ejemplo no
se declaran integrados por añadir el arranque. La integración de su pantalla
final debe guardar configuración y abrir este gate, usando datos reales.

La prueba física debe usar `lib/main.dart`, no `real_label_probe_main.dart` ni
`ocr_validation_main.dart`. Ejecutar análisis y pruebas antes de iniciar la app.
Los resultados y versiones concretas se adjuntan en el informe de validación.
No se abre la cámara automáticamente. Un cierre y reapertura desde el icono
deben volver a mostrar la carga si el proceso arranca de nuevo.
