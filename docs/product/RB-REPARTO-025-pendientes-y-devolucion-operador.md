# RB-REPARTO-025 · Gestión simplificada de paquetes

Decisión aprobada por Danny el 10 de noviembre de 2026. Sustituye, para el flujo actual de Reparto, la elección de una fecha tras una entrega no efectuada.

| Acción | Resultado persistido | Interfaz |
|---|---|---|
| Entregado / Recogido | Resultado efectuado, tarifa vigente del operador registrado y un solo evento | Confirmación breve, check verde y retirada de la lista de pendientes |
| No entregado / No recogido | Incidencia e intento para más tarde en una misma escritura | La tarjeta viaja al icono de bandeja con reloj; aumenta su contador |
| Reintentar | Acceso al servicio no efectuado conservando sus intentos | Dos acciones simétricas, sin pasos de facturación |
| Intentar otro día, al cerrar | No efectuado definitivo y devolución/reasignación al operador | Sin calendario, sin fecha ni repartidor asignados por RiderBiz |

## Reglas

- La lista de paquetes muestra solo los que requieren gestión; retirarlos de esa lista no elimina su registro.
- La última decisión de una parada cierra su ventana y presenta la siguiente parada de la ruta aceptada.
- El acceso Pendientes, arriba a la derecha, reúne los servicios no efectuados para intentar más tarde.
- Las animaciones se ejecutan después de guardar. Si falla el guardado, la tarjeta permanece y la confirmación permite reintentar.
- El cierre revisa todos los servicios sin resolver, incluso pendientes todavía no intentados. Solo se guarda el cierre cuando cada uno tiene resultado.
- Las devoluciones se incluyen en entregas no efectuadas y generan cero ingresos. Una recogida no efectuada se devuelve al operador como tarea para reasignar, sin afirmar que se haya recogido un paquete.
- No se crea trabajo para una futura jornada al elegir Intentar otro día. El operador determina la fecha y el repartidor.
- Los importes siguen usando las tarifas del operador registrado y las instantáneas existentes. Un servicio sin operador/tarifa confirmados queda sin valorar, sin inventar importes.
- Un guardado o confirmación repetidos no duplican resultados ni ingresos. Se conserva la purga de destinatarios reales al resolver definitivamente el servicio.
- Los datos históricos programados con la funcionalidad anterior se conservan; este cambio no reescribe cierres anteriores.
- La navegación inferior, Minimizar y los cambios directos de pantalla Android de la v24.3 no se modifican.
- Con movimiento reducido se omiten los desplazamientos de tarjetas y se mantienen contador y mensaje de guardado.

## Validación incluida

Pruebas del almacén: escritura atómica y reversión ante fallo, reintento, devolución sin arrastre futuro, doble confirmación, ingresos por entrega/recogida, y edición tardía de observaciones.

Pruebas de interfaz: acciones del mismo tamaño en 320/390 dp, ambos temas y texto ampliado; error de guardado; retirada de tarjetas; animación a Pendientes; avance de parada; cierre y devolución al operador. Incluye el recorrido con movimiento reducido.

Las pruebas Flutter y la instalación física las ejecuta el instalador en el Mac conectado al Samsung; no se consideran superadas por los controles estáticos del paquete.
