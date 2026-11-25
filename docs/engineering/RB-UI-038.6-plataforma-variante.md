# RB-UI-038.6 — Restauración de la plataforma en la prueba de alineación

Resultado comunicado de v38.5: 321 aprobadas, 4 fallidas, 0 omitidas en inicio,
Dashboard y jornada. Las cuatro variantes de alineación terminan con
«The value of a foundation debug variable was changed by the test».
No se dispone del nuevo registro completo; no se infieren otras excepciones.

La prueba asignaba debugDefaultTargetPlatformOverride = TargetPlatform.android
y delegaba su restauración en addTearDown. Flutter verifica invariantes al
terminar el cuerpo antes de ejecutar ese callback en la versión del usuario.
Se reemplaza esa mutación manual por
variant: TargetPlatformVariant.only(TargetPlatform.android).
Flutter ejecuta setUp/tearDown de la variante en un try/finally alrededor del
cuerpo de prueba y restaura el valor anterior antes de comprobar invariantes.

Solo cambia bottom_action_alignment_test.dart y esta nota respecto a v38.5.
Permanecen las cuatro combinaciones de tema y escala y todas las expectativas,
las métricas de vista corregidas, las pruebas de navegación y el código de
producción. No se desactiva la comprobación de variables globales.

Referencias oficiales consultadas:
https://api.flutter.dev/flutter/flutter_test/testWidgets.html
https://api.flutter.dev/flutter/flutter_test/TargetPlatformVariant/tearDown.html

Comprobaciones locales: integridad, sintaxis Python, instalación desde base
sintética v38.5, idempotencia, copia/restauración exacta y rechazo previo de
fuentes desconocidas. Cotejo de todas las expectativas y archivos de producción.
Flutter y el Samsung siguen pendientes de validación en el Mac. El instalador
mantiene análisis y pruebas obligatorios antes de instalar en el dispositivo.
