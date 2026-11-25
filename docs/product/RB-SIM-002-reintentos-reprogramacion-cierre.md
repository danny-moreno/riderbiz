# RB-SIM-002 · Reintentos, otro día y cierre de jornada

## Trazabilidad
Base consultada: RiderBiz_Decision_gestion_operativa_entregas.pdf, política de
producto aprobada v1.2 (4/09/2026), apartados 3, 4 y 7.
https://chatgpt.com/library?file_id=libfile_dfae7b5b22f881919d81c26f071710be&account_id=personal

Se aplica la decisión AUSENTE → ¿REINTENTAR HOY? Sí conserva temporalmente los
datos necesarios y permite reintentar; No cierra el resultado sin facturar y
elimina datos del destinatario en el espacio real. Se conserva el historial de
intentos sin duplicar servicios ni importes. Los resultados efectuados eliminan
los datos del destinatario en el espacio real. Los avisos de éxito son verdes
con texto y duran como máximo 2 s; la parada resuelta se cierra automáticamente.

Las instrucciones posteriores del usuario prevalecen: hay entregas y recogidas
con precios independientes; se mantiene la confirmación de resultados aprobada
en las pruebas actuales. El 4/11/2026 se añade expresamente «Otro día» con fecha
futura elegida y confirmada. No se interpreta la antigua referencia a no
confirmar la recogida de bultos en una furgoneta como prohibición de registrar
el resultado de una recogida contratada. Este cambio no rediseña el GPS ni
certifica como implementados otros requisitos del documento de septiembre.

## Reglas implementadas
- Cada servicio no efectuado ofrece reintentar hoy, cerrar resultado sin
  reintento o programar para otro día. El reintento vuelve a pendiente en la ruta.
- Los reprogramados salen del recorrido de hoy y no se consideran completados
  ni generan ingresos. Se conservan los datos temporales para realizarlos.
- Al abrir una nueva jornada se recuperan los reprogramados que ya correspondan;
  los futuros esperan su fecha. La identidad se conserva sin duplicaciones.
- No se permite cerrar si quedan servicios pendientes o una decisión sin resolver.
- El cierre exige confirmación, se guarda antes de mostrar el resumen, detiene
  la ubicación y desactiva la jornada. Repetir la petición no crea otro cierre.
- Se guardan resumen operativo e informe económico por operador, tipo, versión
  y precio aplicado. Solo se suman servicios efectuados con tarifa completa.
- Gastos del día aún no asignados a un cierre: se asignan una sola vez. Los
  gastos añadidos después del cierre quedan en contabilidad y no alteran el cierre.
- El informe es documentación económica de apoyo; no presenta declaraciones ni
  certifica deducibilidad. Las monedas se muestran separadas; no se inventa cambio.
- Los cierres y CSV excluyen nombres y direcciones de destinatarios. Al resolver
  un servicio reprogramado real se purgan también sus datos temporales históricos.
- La cuenta básica ve trabajo y gastos, sin ingresos del negocio ni gastos
  exclusivos del autónomo. Su resumen cerrado se envía al buzón simulado una vez.
- La simulación conserva base y preferencias separadas de la cuenta real.

## Validación y límites
Análisis Dart de los archivos modificados y las pruebas: sin incidencias.
24 comprobaciones ejecutadas directamente contra el modelo Dart de cierre.
10 pruebas nuevas para Flutter: reglas, fechas, persistencia, privacidad,
rollback de fallos, tarifas, duplicados, pantalla de cierre y vista básica.
Estas pruebas Flutter y la batería completa se ejecutarán en el Mac antes de
instalar. No se afirma que hayan pasado aquí ni que el Samsung esté actualizado.
El servicio de enlace entre cuentas reales sigue separado del buzón simulado.
