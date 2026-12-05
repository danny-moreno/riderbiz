# Alta de operador simplificada e IVA estimado (05-12-2026)

Aprobado por Danny el 05-12-2026: diseño simplificado en claro y oscuro, «Tus precios son: Sin IVA · Con IVA», IVA del ticket y cierre sin IVA.

## Qué cambia
- **Añadir operador.**
  - Al escribir, sale una lista de operadores de última milla de la lista única, solo con el nombre en texto y sin logos.
  - Al elegir uno, la duración pasa a «Definitivo».
  - Las tarifas las introduce siempre el repartidor: RiderBiz no las rellena ni las sugiere.
- **Tarifas.**
  - Cada tarifa guarda si sus precios llevan IVA (`pricesIncludeVat`, migración v7). Las anteriores quedan como «Sin IVA».
  - La elección se copia en cada servicio al completarse (`vatIncludedSnapshot`).
- **Gastos.**
  - Se indica el IVA del ticket: 21 %, 10 %, 4 % o «No sé».
  - Un gasto con «No sé» cuenta entero.
- **Cierre, Cuentas y panel.**
  - El resultado sale sin IVA: ingresos sin IVA menos gastos sin IVA.
  - Debajo aparecen el IVA de los ingresos y el de los gastos, como estimación.
  - Los cierres anteriores no cambian.
- **Entregas en punto de recogida.** Cobran la tarifa de entrega del operador.

## Cumplimiento
- **Apoyo administrativo, no asesoramiento fiscal (DEC-2026-001).** RiderBiz no presenta impuestos ni calcula IRPF.
- **IVA general del 21 % para los servicios** (art. 90 de la Ley 37/1992).
- **Canarias (IGIC), Ceuta y Melilla (IPSI).** No se estima nada; el territorio se deduce de los códigos postales de las zonas de trabajo.
- **Logos de operadores.** No se usan sin autorización escrita. El nombre en texto está amparado como uso descriptivo (art. 14.1.c del RMUE y art. 37 de la Ley 17/2001).
- **Sin datos personales nuevos.**

## Capturas
- Prototipos HTML: `alta_operador_*`, `gastos_ticket_*`.
- App real (pruebas de widgets): carpeta `app/`.

## Pendiente
La lectura automática del importe y el IVA del ticket al escanearlo. Necesita tickets reales para afinarse.

## Cierre de jornada en «Cuentas» y aviso de tickets (05-12-2026, 22:40)

- Propuesta de Danny: no hay pantalla de informe aparte. Al cerrar la jornada se abre «Cuentas» en «Día», con «He guardado tu jornada.», el aviso de carga recomendada, el resultado sin IVA, «Tu reparto» (entregas, recogidas, no efectuados, punto de recogida), el aviso de servicios sin tarifa (se toca para completarla) y «Copiar CSV de la jornada».
- «Cuentas» en «Día» muestra «Tu reparto» de cualquier jornada cerrada ese día; en «Semana» y «Mes» no.
- «Cuentas» cuenta también las entregas en punto de recogida (antes no las sumaba).
- Aviso del ticket: la foto no sirve como respaldo legal (no es digitalización certificada, Orden EHA/962/2007 y RD 1619/2012); el original se entrega al asesor o se conserva en papel 6 años (art. 30 del Código de Comercio).
- «Jornadas anteriores» sigue abriendo el informe congelado de cada cierre pasado.
- Capturas: app/cuentas_cierre_{claro,oscuro}.png, app/cuentas_cierre_reparto_*.png, app/cuentas_cierre_final_*.png. Datos ficticios.

## Aviso del ticket, versión final (05-12-2026, 22:55)
- Texto aprobado por Danny, corto: «La foto NO sustituye al ticket original · RiderBiz la usa solo para preparar los informes para tu asesor · Añade solo gastos deducibles: factura o ticket con tu NIF · Entrega el original a tu asesor o guárdalo hasta el 31/12/AAAA (6 años). RiderBiz no se hace responsable de él.»
- Verificación: una foto simple puede valer como copia si garantiza autenticidad, integridad y legibilidad (art. 20 RD 1619/2012), pero la prueba recae en el repartidor; solo la digitalización certificada con software homologado (Orden EHA/962/2007, art. 7) permite destruir el papel con seguridad. Un ticket simple no permite deducir IVA.

## Operadores y tarifas: correcciones y lista nueva (05-12-2026, 23:28, aprobado por Danny sin fallos)
- «Agregar operador» abre el alta aprobada (lista de operadores, «Definitivo», red de puntos), en barra fija bajo la lista.
- «Sin IVA · Con IVA» y «Solo hoy · Por días · Definitivo» en partes iguales con espacios simétricos (EqualChoiceRow).
- Lista: «Habituales» (sin fecha de fin) arriba; «Colaboraciones puntuales» (Solo hoy / Por días) abajo, con «Activo hasta» o «Terminado el». Acciones zona, editar y eliminar agrupadas.
- Eliminar: baja lógica (operador inactivo y tarifas cerradas en ese momento); las tarifas y los importes pasados se conservan. Volver a añadirlo lo recupera.
- «Cuentas» del día: un solo «Copiar CSV del día» aunque haya varias jornadas.
- Capturas: app/operadores_lista_*, app/operadores_eliminar_*, app/editar_tarifas_*, app/alta_nacex_*. La maqueta HTML operadores_lista_oscuro.* queda sustituida por las capturas reales.
- Verificación: análisis limpio, batería 1514 pruebas, build release instalada en RF8M204LPGA.
