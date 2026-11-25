# RB-DEPLOY-036.3 — Verificación del arranque Android

La v36.2 se ha instalado y el propietario ha confirmado visualmente que el
icono en modo claro está corregido. Esta reparación afecta al verificador.

Se consultan los buffers main/crash sin limitar la etiqueta a flutter:I.
Además del proceso activo se admite la consulta por UID de esta aplicación,
limitada a un intervalo posterior a su cierre para descartar mensajes antiguos.
No se limpian registros. Los errores de comunicación se conservan en el resumen.

Si falta el marcador, se verifica la pantalla visible de la misma aplicación:
acceso con sus textos específicos, o los cinco accesos del Dashboard junto a la
revisión exacta. Se exige foco en RiderBiz y proceso activo. El XML temporal se
elimina y no se guarda su contenido. Un cierre fatal sigue siendo un fallo.
No se confirma el Dashboard a partir de una instalación o de un proceso activo.

--verificar-arranque comprueba las fuentes y el APK local, exige que su SHA-256
coincida con el instalado y abre la app para verificarla. No recompila ni instala
una APK. Antes, actualiza únicamente las herramientas con la copia de seguridad
y los controles de fuentes del instalador, y ejecuta sus pruebas de Python.

Sin esta opción se conserva el flujo completo de análisis, todas las pruebas,
compilación, instalación con -r y verificación. No se modifica ningún Dart,
Kotlin, recurso gráfico, pubspec, dato, tarifa ni identidad de la APK v36.2.
La migración de plugins a Built-in Kotlin queda fuera de este fallo de arranque.
