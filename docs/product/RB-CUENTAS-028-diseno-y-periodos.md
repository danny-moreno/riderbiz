# RiderBiz · Cuentas · v28

Diseño validado el 11 de noviembre de 2026, referencia visual en claro y oscuro:
«Cuentas RiderBiz con datos de ejemplo». Solo el modo de simulación presenta
una franja de datos ficticios; la cuenta real no carga valores de la maqueta.

Orden: título Cuentas y «Así va tu negocio»; selector Día/Semana/Mes; navegación
de periodo; resultado registrado antes de impuestos con ingresos/gastos en
paralelo; aviso de servicios sin tarifa; Añadir gasto; operadores; gastos por
categoría; Jornadas anteriores e Informes. Se adapta a texto ampliado sin recortar
etiquetas. Se conservan los degradados y el botón Minimizar de v27.1.

La consulta de Cuentas es de solo lectura sobre cargas actuales y archivadas.
Una semana va del lunes al domingo. Los periodos usan límites de calendario
locales e intervalo inicio incluido / final excluido. Se deduplican los mismos
identificadores dentro de una jornada, conservando los IDs reutilizados en otras.

La valoración reutiliza WorkdaySummary.build, sus tarifas guardadas y sus reglas
de moneda, versión y tipo de servicio. Solo entregas/recogidas efectuadas generan
ingresos. Los registros sin fecha válida no se asignan a un periodo y se avisa.
El resultado registrado resta gastos en EUR a ingresos en EUR; otras monedas se
muestran separadas. No calcula impuestos ni convierte monedas. Las tarifas
incompletas se señalan sin inventar importes. No modifica cierres ni tarifas.

Los empleados consultan sus gastos de trabajo sin ingresos del negocio ni gastos
privados del titular. Cada categoría abre fechas, importes y notas originales.
Informes conserva el módulo existente y abre el mes correspondiente a la fecha
consultada. El histórico consulta los cierres guardados. No se añade otra pestaña
a la barra Inicio/Jornada/Reparto/Equipo/Más. El gráfico del Dashboard se conserva.

Pruebas añadidas: límites por día/semana/mes, años y febrero bisiesto, selección
de operaciones, monedas, versiones, deduplicación, simulación, permisos y widgets
con 320/390 dp, ambos temas y texto ampliado. El instalador exige análisis y suites
Flutter sin omisiones en el Mac. En el entorno de preparación solo se comprueban
sintaxis, integridad, geometría y actualización protegida; no dispone de Flutter
ni del teléfono USB. No confirma instalación física hasta verificar el APK.
