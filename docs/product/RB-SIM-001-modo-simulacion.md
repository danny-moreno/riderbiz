# RB-SIM-001 · Modo simulación integral local

Se conserva el diseño aprobado, incluidos los degradados de v14.3. Jornada y Más
abren el mismo simulador. El bloque de pruebas duplicado desaparece dentro del
modo completo; las herramientas técnicas permanecen separadas en la cuenta real.
Los hosts antiguos de widgets mantienen su ensayo en memoria para compatibilidad.

## Aislamiento y persistencia

WorkspaceStore utiliza riderbiz.workspace.simulation.v1 en lugar de la clave real
riderbiz.workspace.local.v1. La base SQLite es riderbiz_simulation_v1. No se copia
el perfil, las tarifas ni los gastos de la cuenta real. Los cambios se guardan
antes de confirmar la acción; salir espera las escrituras pendientes. Reiniciar
solo opera sobre el almacén y la base de simulación. Se impide abrir dos instancias
simultáneas desde el lanzador de la app. El indicador y la salida están por fuera
del navegador del simulador, de modo que acompañan a sus ventanas y pantallas.

## Escenario y operaciones

50 paquetes de hoy: 40 entregas, 10 recogidas, 20 paradas agrupadas y 4 zonas de
furgoneta con pasillo. Cuatro operadores y tarifas de entrega/recogida ficticias,
36 servicios históricos de tres días anteriores y gastos de combustible y
reparación de ejemplo. Los importes se calculan en céntimos. Solo en este almacén
los fixtures alimentan los informes; el filtro de la cuenta real se mantiene.

La lectura sintética ensaya confirmaciones verdes, duplicados rojos y zona sin
abrir la cámara ni escribir en la base del lector real. La carga viene precargada;
se guardan los identificadores cuya lectura se ha ensayado. No sustituye validar
el reconocimiento OCR real. El motor local ofrece un orden de ensayo y líneas
entre puntos, sin atribuirle distancia o tiempo de conducción calculados. Puede
seleccionarse VROOM/OSRM para calcular realmente la carga ficticia, si los servicios
están conectados. El motor de la jornada real permanece sin cambios.

Las vistas de autónomo y trabajador usan el mismo escenario de ensayo, no son
una prueba de autorización real. La versión básica oculta ingresos fiscales y
la factura de suscripción del autónomo. El enlace mediante QR se representa con
un gateway local: caduca, consume el ticket una sola vez y guarda los resúmenes
en un buzón ficticio. No valida dos dispositivos ni el servicio de cuentas.

Se pueden añadir gastos, modificar tarifas, revisar balances, copiar CSV marcado
como SIMULACIÓN, editar el perfil y la furgoneta, practicar el alta y registrar
una factura de suscripción de ejemplo, sin cobro ni validez fiscal. Los informes
siguen siendo documentación de apoyo: no presentan IVA/IRPF ni declaraciones.

Cambiar de perfil o motor y reiniciar devuelve al Dashboard para descartar vistas
con datos anteriores. El Dashboard se refresca al cerrar los controles. La entrada
y el final del alta reutilizan la transición aprobada de carga del Dashboard.

## Validación y límites

Análisis Dart de todos los archivos modificados y las pruebas nuevas: sin
incidencias. 29 comprobaciones ejecutadas sobre la fábrica de datos y sus modelos
puros. Las 11 pruebas Flutter nuevas cubren aislamiento, tarifas y balances,
persistencia, rollback, QR de un uso, concurrencia, reordenación de pendientes,
lectura y salida del modo. Se añaden a la batería, no se eliminan ni omiten tests.

La ejecución Flutter en este entorno quedó bloqueada por la revisión automática
al detectar un acceso no autorizado a metadatos del entorno. No se solicitan ni
utilizan esas credenciales. Las comprobaciones de datos y análisis no requieren
ese acceso. No se afirma haber ejecutado widgets ni instalado el Samsung aquí.
El instalador exige análisis y toda la batería Flutter sin omisiones en el Mac
antes de compilar e instalar. La revisión visual y física sigue pendiente.
