# RiderBiz · Ingresos por equipo y detalle por repartidor · v29

Se añade «Ingresos por equipo» debajo de Ingresos por operador en Cuentas del
administrador. Cada fila identifica al repartidor y sus ingresos registrados en
el periodo seleccionado; otras monedas permanecen separadas. Este bloque no
vuelve a sumar los servicios del equipo al resultado de la actividad personal.

Al tocar una fila se reutiliza AccountsScreen con nombre destacado del
repartidor, mismo periodo Día/Semana/Mes, resultado, ingresos, gastos, operadores,
categorías e histórico. El administrador consulta la información recibida sin
modificar la cuenta ajena: «Ver gastos» ocupa la posición de «Añadir gasto».
Histórico e Informes abren exclusivamente los cierres de ese repartidor.

Los registros se asignan por identificador de miembro enlazado, nunca por nombre.
Dos personas con el mismo nombre no comparten datos. Los snapshots sucesivos se
reemplazan por fecha de recepción, no se suman dos veces. Las proyecciones de
consulta son copias profundas en memoria, separadas del almacén del administrador.
Se excluyen gastos privados del trabajador también en los informes consultados.
Una cuenta sin resumen recibido muestra Pendiente y «—», no un cero ficticio.

Estado de integración: el servicio de enlace entre cuentas reales sigue pendiente
en la base existente. En modo real el bloque lo indica; no inventa miembros ni
datos sincronizados. La navegación y el detalle se pueden practicar en simulación
con la cuenta ficticia Pat ya enlazada. Sus registros están separados y guardados
en simulationTeamAccounts. La actualización añade esos datos de prueba una sola
vez a simulaciones antiguas, conservando carga, ruta, gastos y configuración.
Otros miembros ficticios sin resumen aparecen pendientes. Los resúmenes antiguos
que solo tienen nombre no se atribuyen automáticamente a una cuenta.

Se conservan la barra Inicio/Jornada/Reparto/Equipo/Más, Minimizar y su burbuja,
las tarifas, la valoración central, el cierre de jornada y el informe aprobado.
Pruebas añadidas: pertenencia por ID, nombres iguales, monedas/datos separados,
gastos privados, snapshots sucesivos, aislamiento profundo, migración idempotente,
navegación al detalle y sus informes en ambos modos y con texto ampliado.

Las pruebas Flutter se ejecutan en el Mac antes de instalar el APK. Aquí solo
se comprueban sintaxis, integridad y actualización protegida; no hay acceso al
SDK Flutter ni al teléfono. No se confirma el despliegue hasta verificar Android.
