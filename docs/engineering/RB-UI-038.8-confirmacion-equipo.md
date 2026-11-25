# RB-UI-038.8 — Confirmación de trabajador y diagnóstico del lector

## Confirmación del equipo

Dashboard usa un Navigator de trabajo dentro del Navigator de la aplicación.
showDialog abre por defecto en el navegador raíz. Sus dos botones usaban el
contexto de TeamScreen y por ello hacían pop de la ruta de trabajo, dejando
abierto el diálogo raíz y sin completar su Future. Se usa ahora dialogContext
del builder en ambos botones. Confirmar y Cancelar cierran el diálogo correcto.
Se mantienen confirmación explícita, gateway, tarifas, simulación y datos reales.

Se añade una regresión con la SimulationTeamScreen y el gateway simulado reales,
una ruta de equipo sobre un Navigator anidado, ambos temas y ambas acciones.
Comprueba cierre, conservación de la pantalla, worker añadido solo al confirmar,
reintento tras cancelar, botón disponible y ausencia de excepciones.
El validador incluye esta regresión en el bloque previo a la suite completa.

## Lector de la cuenta real

Danny confirma que al pulsar Escanear paquete no cambia el Dashboard. El código
distribuido conecta ese botón con WorkdayScreen(initialReading: true). No hay
traza del dispositivo que permita atribuir el fallo a cámara, permisos, carga o
navegación, y lib/main.dart pertenece al repositorio (su hash está fijado pero su
contenido no se distribuye aquí). No se afirma resuelto el lector.

Se añade --diagnostico-lector al instalador. Tras reproducir el fallo recopila
la entrada local main.dart, identidades y logs recientes limitados al UID/PID
de RiderBiz en el Samsung autorizado. No aplica fuentes, compila, instala,
limpia logs, modifica cuentas ni reinicia la aplicación. El registro queda en
Desktop/registros y puede adjuntarse para localizar el fallo real.

## Comprobaciones

Se actualiza la identidad de compilación y se mantiene el cotejo previo de
hashes. Las pruebas existentes no se modifican. Se comprueban sintaxis Python,
integridad, actualización desde base sintética v38.7, copia/restauración,
idempotencia, rechazo de cambios desconocidos y recolección con adb simulado.
No hay Flutter ni Samsung en este entorno. La regresión nueva y las pruebas
completas requieren ejecución en el Mac. No se declaran aprobadas de antemano.
