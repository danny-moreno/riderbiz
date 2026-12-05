# RB-PUNTO-001 · Entregar un paquete pendiente en un punto de recogida del operador

- Estado: **aprobado por Danny (02/12/2026, diseño v5) e implementado (03/12/2026)**; pendiente de prueba en el móvil.
- Relacionado: DEC-2026-007 (taquilla o punto como parada), RB-RUTA-040 P4 (cierre «Devolver N y cerrar», pendiente), RB-OPS-001, DEC-2026-001, DEC-2026-003, DEC-2026-006, DEC-2026-008.

## 1. Problema
Cuando el destinatario está ausente, muchos operadores permiten (o piden) dejar el paquete en uno de sus puntos o taquillas. Hoy RiderBiz solo registra «Ausente» → «Reintentar hoy» o «Devolver al operador». Un paquete dejado en un punto queda mal registrado (como devuelto, sin ingreso) y el repartidor no tiene a mano los puntos de su zona.

## 2. Evidencia y fuentes de ubicaciones (revisado 02/12/2026)

Regla aplicada: solo fuentes oficiales con licencia que permita uso comercial en una app de terceros. Nada de extraer datos de apps ni de webs.

| Operador (listado) | Red de puntos (nombre oficial) | Fuente oficial de ubicaciones | ¿Utilizable por RiderBiz? |
|---|---|---|---|
| Correos | Oficinas, CityPaq, Pudos | Ficheros CSV/XML gratuitos, actualización diaria ([correos.es](https://www.correos.es/es/es/empresas/ecommerce/refuerza-la-logistica-de-tu-ecommerce/bases-de-datos-de-puntos-de-entrega)) | **No todavía**: la página no indica licencia ni condiciones de reutilización. Sin licencia expresa no se puede asumir uso comercial. Hay que pedir confirmación por escrito a Correos. |
| InPost Spain | Taquillas y puntos InPost | API «Points» de ShipX (documentación oficial en Polonia; no consta si cubre España) | **No**: no hay condiciones publicadas para ese uso; la falta de token no equivale a permiso. |
| GLS | ParcelShop y Parcel Locker | Servicio web ParcelShop de ShipIT, credenciales que da GLS al cliente | **No**: acceso por contrato de envío; RiderBiz no es cliente remitente. |
| SEUR (y DPD) | Pickup y taquillas | Sin API pública oficial encontrada | **No**. |
| UPS | Access Point | UPS Locator, bajo UPS Technology Agreement | **No**: licencia ligada a envíos UPS; obliga a descartar los datos al terminar la sesión. |
| DHL Express / DHL Parcel | ServicePoint / Packstation | DHL Location Finder (portal de desarrolladores) | **No sin acuerdo**: no pudimos leer sus términos; los antiguos del buscador DHL limitaban a uso privado no comercial. |
| FedEx, Amazon (Hub), NACEX, MRW, CTT Express, Ecoscooting, Celeritas/Citibox | Tienen o anuncian puntos, a verificar uno por uno | Sin fuente oficial con licencia localizada | **No**. Pendiente de verificar con fuente oficial antes de marcarlos en el registro. |
| OpenStreetMap (no es de un operador) | Taquillas y oficinas etiquetadas por voluntarios | ODbL: uso comercial permitido con atribución; la base derivada debe compartirse con la misma licencia | Legal, pero **no es fuente oficial** e incompleta. Solo con aprobación expresa de Danny como excepción. |

**Conclusión:** hoy ninguna fuente oficial de ubicaciones es utilizable legalmente sin un permiso escrito del operador. Por eso se propone que el repartidor dé de alta él mismo los puntos que usa (guardado local), y pedir a Correos la licencia de sus ficheros como segunda fase.

### Registro de operadores con red de puntos (v3, nombres verificados el 02/12/2026)
Se añade al listado único `operadoras_espana.json` un campo `pickupNetwork` con el nombre propio de la red, la fuente y la fecha de revisión. Es un dato público del operador, no personal. No incluye ubicaciones.

| Operador | Nombre de la red (se muestra en la app) | Fuente |
|---|---|---|
| Correos | Oficinas de Correos y CityPaq | correos.es (bases de datos de puntos de entrega) |
| Correos Express | Paq Punto | Alimarket, lanzamiento 2025 (falta página oficial) |
| SEUR | SEUR Pickup | Sala de prensa de SEUR, 2024 |
| GLS | GLS ParcelShop y Parcel Locker | gls-spain (ParcelShops) |
| InPost Spain | Punto Pack y Lockers | inpost.pt / prensa 2026 (falta página oficial .es) |
| UPS | UPS Access Point | ups.com |
| DHL Parcel / DHL Express | DHL ServicePoint | dhl.com/es-es (ServicePoints) |
| CTT Express | Collectt Express (Puntos Collectt y Locky Collectt) | Nota de prensa CTT Express 2023 / Alimarket |
| Citibox / Celeritas | Punto Celeritas | Prensa sectorial (falta página oficial) |
| NACEX | NACEX.shop | Prensa sectorial 2025 (falta página oficial) |

- «PaKeterías» queda excluida hasta tener información (decisión de Danny, 02/12/2026).
- Las redes marcadas con «falta página oficial» se confirman en la web del operador antes de fijarlas en el código.

### Activación a un toque (decisión de Danny, 02/12/2026)
Debajo de cada operador con red, en la pantalla inicial «Tus operadores habituales», en «Añadir operador» y en la ficha del operador, aparece un interruptor «Entrego en pick-up» con el nombre de su red (diseño: `03_UX_UI_DESIGN/05_Prototypes/RB-UI-operador-pickup-un-toque_propuesta_2026-12-02.png`). Viene apagado. Activado, la tarjeta de pendientes de ese operador muestra «En pick-up». En operadores sin red no aparece.


### Textos con el nombre de cada red (decisión de Danny, 02/12/2026)
Se quita «pick-up» de los textos. El interruptor dice «Entrego en <red>» y el botón de la tarjeta de pendientes muestra el nombre corto de la red (diseños `RB-UI-tarjeta-pendiente-nombre-red_v4_2026-12-02.png` y `RB-UI-pantallas-operadores-nombre-red_*_2026-12-02.png`).

| Operador | Interruptor | Botón de pendientes |
|---|---|---|
| Correos | Entrego en Oficinas de Correos y CityPaq | Oficina o CityPaq |
| Correos Express | Entrego en Paq Punto | Paq Punto |
| SEUR | Entrego en SEUR Pickup | SEUR Pickup |
| GLS | Entrego en GLS ParcelShop y Parcel Locker | ParcelShop |
| InPost Spain | Entrego en InPost Punto Pack y Lockers | Punto Pack o Locker |
| UPS | Entrego en UPS Access Point | Access Point |
| DHL Parcel / Express | Entrego en DHL ServicePoint | ServicePoint |
| CTT Express | Entrego en Collectt Express | Collectt |
| Citibox / Celeritas | Entrego en Punto Celeritas | Punto Celeritas |
| NACEX | Entrego en NACEX.shop | NACEX.shop |

## 3. Relación con decisiones previas
- **DEC-2026-007** cubre otro caso: la etiqueta ya dice que el paquete va a una taquilla (la parada es el punto desde la lectura). Aquí el paquete iba a domicilio y se desvía al punto tras una ausencia. Ambos comparten el mismo registro de puntos («punto <operador>», dirección y CP).
- **P4 «Devolver N y cerrar»**: no lo contradice. Un paquete dejado en punto queda resuelto y ya no entra en los N a devolver. En la lista del cierre se añade, por paquete, la opción «Dejar en punto» si su operador tiene red.
- **Estados propios de RiderBiz**: nuevo estado `delivered_point` («Entregado en punto de recogida»), definitivo y resuelto, con la hora. Se guarda sin datos del destinatario (`withoutRecipient`, DEC-2026-008).

## 4. Requisito y flujo (v2, corrección de Danny del 02/12/2026)
Danny decidió que cada botón solo confirma su acción y que «En pick-up» solo confirma que la entrega se ha hecho, para la contabilidad. Por eso **se retiran** el punto sugerido, el desplegable de puntos, «Cambiar punto», el alta de puntos y la parada en el punto. RiderBiz no guarda ubicaciones de puntos, y desaparece el problema de licencias de datos.

1. Solo la tarjeta de un paquete no entregado que queda pendiente cambia; la de la parada no. Conserva la superficie aprobada de `ParcelIdentityCard` (degradado `finance` sobre `surface`, borde `finance` al 35 %). Diseño v5 renderizado con el tema real de la app: `03_UX_UI_DESIGN/05_Prototypes/RB-UI-tarjeta-pendiente-v5_{oscuro,claro}_2026-12-02.png`.
2. La etiqueta ámbar «No entregado · Reintento pendiente» y el botón grande «Reintentar» se sustituyen por una etiqueta ámbar pulsable **«Reintentar»** (decisión de Danny, 02/12/2026): con un toque vuelve a incluir el paquete en el optimizador de ruta (el mismo efecto que el «Reintentar» actual, `retryWorkJob`). Como siempre, la optimización solo se recomienda; no se aplica sola.
3. Debajo, tres botones a un toque: **Entregado · <nombre de la red> · No entregado**. «Entregado» lo deja como entregado; el botón de la red guarda `delivered_point`; «No entregado» lo deja como no efectuado y devuelto al operador (el mismo registro que P4). Los tres lo sacan de la lista de pendientes. El botón de la red solo sale si el operador tiene red y el repartidor la ha activado.

### Criterios de aceptación medibles
- 1 toque por paquete pendiente. Hoy un paquete dejado en pick-up se registra mal como devuelto.
- El paquete cuenta en el informe y en el CSV como «Entregado en punto», separado de «Entregado» y de «Devuelto», y no entra en «Devolver N y cerrar» (P4).
- Tests: transición `absent (pendiente) → delivered / delivered_point / devuelto`, que no entre en P4, purga del destinatario y recuento en el informe.

## 5. Efecto contable (pendiente de confirmación de Danny, 02/12/2026)
La tarifa de la entrega en punto queda pendiente. Mientras tanto, `delivered_point` cuenta como servicio efectuado **sin importe**, marcado «tarifa pendiente» en el informe y en el CSV. No se aplica ninguna tarifa por defecto.

## 6. Cumplimiento (DEC-2026-006)
- **Licencias de datos:** no se cargan ubicaciones de ningún operador sin licencia expresa. Advertencia: descargar los ficheros de Correos y meterlos en la app hoy incumpliría la regla, porque la página no da licencia.
- **Contrato con el operador y consumidores:** dejar en un punto solo es válido si el procedimiento del operador lo permite. RiderBiz no lo decide: solo registra lo que hizo el repartidor, y no sustituye el justificante de entrega en la app del operador. RiderBiz no avisa al destinatario (ningún flujo depende de su teléfono o email).
- **RGPD (v2):** no se guarda ningún dato del punto. Solo cambia el estado del paquete, sin datos del destinatario. No hay datos nuevos, transferencias ni destinatarios nuevos, así que no procede EIPD.
- **Permisos del sistema:** no hace falta ningún permiso nuevo.

## 7. Fase 2 (retirada en v2; se conserva como referencia)
Danny pide a Correos (Atención al Cliente, 915 197 197, o su contacto comercial) confirmación escrita de que los ficheros de Oficinas, CityPaq y Pudos pueden usarse en una app comercial de terceros. Con esa licencia, el desplegable se rellenaría con los puntos oficiales de Correos dentro de las zonas del repartidor, sin alta manual.

## 8. Contraste con la lista de Danny (genei.es, actualizada en septiembre de 2026)
La página de genei es de un tercero: sirve de referencia y cada nombre se confirma en la web del operador. Coincide con los nombres de la tabla en InPost, SEUR, UPS, Correos, DHL y CTT. En España la red de CTT se presenta como «Collectt Express» (Alimarket), por eso se usa ese nombre. genei no recoge GLS, Celeritas, NACEX ni Correos Express, ni ninguna red llamada «PaKeterías».

## 9. Implementación (03/12/2026)
- Listado único v0.7: `pickupNetwork` (nombre, botón, fuente, fecha) en Correos, Correos Express, SEUR, GLS, InPost Spain, UPS, DHL Express, DHL Parcel, CTT Express, Citibox / Celeritas y NACEX. Sin ubicaciones.
- `lib/features/operator_identification/pickup_networks.dart`: redes y nombre de operador → red (DPD → SEUR Pickup, Mondial Relay → InPost, «GLS (Logisfashion)» → GLS).
- Interruptor `PickupNetworkSwitch` («Entrego en <red>», apagado por defecto) en el registro inicial, en Añadir operador y en Operadores y tarifas. Se guarda en `setup['pickupNetworks']` (ids de red, en el móvil).
- Tarjeta de pendientes (`ParcelIdentityCard`): etiqueta «Reintentar» (vuelve a la ruta y pregunta «¿Deseas optimizar?») y tres botones de un toque: Entregado · <red> · No entregado (devuelto al operador).
- Estado `delivered_point`: resuelto, sin importe y con `tariffPending`; purga del destinatario como cualquier resultado; no se tarifica solo con tarifas posteriores; no entra en «Devolver N y cerrar». En el informe: «N entregas en punto de recogida · tarifa pendiente»; en el CSV: «Entregas en punto de recogida (tarifa pendiente)».
- Tests: `test/features/workspace/pickup_point_delivery_test.dart` y el flujo completo en `parcel_workflow_widget_test.dart`.
- Corrección tras la prueba de Danny (03/12/2026): «Revisar uno a uno» del cierre de jornada usa también la tarjeta aprobada, con los mismos botones de un toque; «Reintentar» desde ahí vuelve a la ruta y deja la jornada abierta. El resumen del cierre cuenta las entregas en punto como entregadas.
- Correcciones tras la segunda prueba de Danny (03/12/2026): la tarjeta de parada muestra siempre el operador (antes solo si la parada mezclaba operadores) y su «No entregado» usa el círculo con aspa; los textos de los tres botones van siempre en una línea, con el mismo tamaño para los tres; sin red de puntos se mantiene la misma distribución (Entregado a la izquierda, No entregado a la derecha); la ventana de «Revisar uno a uno» es más ancha.
