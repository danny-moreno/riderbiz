# RB-RUTA-040 · Optimizador de ruta: análisis de referencia y propuesta priorizada

- **Estado:** PROPUESTA con aprobaciones parciales. Danny aceptó las recomendaciones el 30/11/2026: empezar por P1 y las condiciones de la foto del paquete (E3). P1 implementado y pendiente de la batería RB-QA-001 y de la prueba en el Samsung. B1 (alojamiento del motor) y cualquier contratación con terceros quedan aplazados por Danny hasta gestionar los permisos y registrar la startup; mientras tanto el motor funciona en el Mac con el móvil conectado. B2 y B3 siguen sin decidir. P2 (voz e ID al leer) instalado el 30/11/2026; la miniatura de orden de carga queda pendiente. El resto no se implementa hasta su aprobación.
- **Fecha:** 30/11/2026
- **Relacionado:** ADR-004 (PROPUESTO), ADR-003, ADR-011, ADR-012, DEC-2026-001, DEC-2026-004, DEC-2026-008, DEC-2026-009, RB-REPARTO-025, RB-REPARTO-026, RB-SIM-002, RB-QA-001, ADR-008 y ADR-010 (planificados).
- **Regla de instalación:** un solo cambio por instalación y batería RB-QA-001 completa antes de instalar en el Samsung.

## 0. Resumen para decidir

1. La referencia externa resuelve bien cinco cosas que RiderBiz todavía no tiene: un número de parada corto que no cambia, la ubicación del paquete dentro del vehículo, el reordenado por grupos dibujados en el mapa, la edición de varias paradas a la vez y un modo de ahorro de batería.
2. RiderBiz ya tiene la base técnica: `RouteOptimizationPort`, VROOM + OSRM, paradas bloqueadas, reoptimización solo de pendientes, propuesta que no se guarda hasta aceptarla, zonas de carga por localidad y cierre con resumen económico.
3. Propongo siete cambios en este orden, uno por instalación: **(P1)** ID de parada fijo, **(P2)** hueco en la furgoneta y voz durante la lectura, **(P3)** cambiar varias paradas a la vez, **(P4)** cierre de jornada en 3 toques, **(P5)** grupos dibujados en el mapa, **(P6)** ahorro de batería, **(P7)** tipos de parada con tiempo de servicio. Dictado por voz y foto del paquete (solo para identificarlo, decisión de Danny del 30/11/2026) quedan en evaluación con condiciones; pasar paradas queda pendiente de pruebas reales con repartidores; los códigos de portal se descartan.
4. Hay **tres bloqueos previos** que no dependen de la referencia y conviene resolver antes de lanzar: el motor de ruta apunta a `127.0.0.1` (en un móvil sin cable no hay servidor), el mapa usa las teselas públicas de OpenStreetMap (su política no admite apps comerciales con uso intenso) y ADR-003 todavía describe el nombre del destinatario como medio para localizar el paquete, en contra de DEC-2026-008.

## 1. Cómo funciona la referencia (solo fuentes oficiales públicas)

Leído el 30/11/2026 en spoke.com/route-planner, spoke.com/dispatch, spoke.com/dispatch/pricing, routeplannerhelp.spoke.com y help.spoke.com (artículos de alta de paradas, cambios de paradas, ajustes, navegación y batería, importación, zonas de reparto, cambios en ruta activa, prueba de entrega, notificaciones y precios) y developer.dispatch.spoke.com. Se usa solo como inspiración funcional: no se copian marca, textos, diseño ni activos.

| Área | Qué hace | Relevancia para RiderBiz |
|---|---|---|
| Entrada de paradas | Escribir, mantener pulsado en el mapa, dictar varias direcciones, foto de manifiesto o PDF, escanear una etiqueta, hoja de cálculo, copiar de una ruta pasada, compartir por QR o enlace | RiderBiz ya captura por etiqueta con OCR, que es su ventaja. Dictado y QR, en evaluación |
| Restricciones | Ventanas horarias, prioridad «primero / auto / último», tiempo en parada (1 min por defecto, editable por parada o por tipo), inicio y fin con hora, ida y vuelta, tipo de vehículo; en la versión de flotas, capacidad por peso | RiderBiz ya modela ventana, prioridad, tiempo de servicio (60 s), recogida y bloqueo. Falta inicio/fin configurable y tipos de parada |
| Agrupar en el mapa | El conductor rodea grupos de paradas en el orden en que quiere visitarlos; las no agrupadas van entre grupos o al final. La versión de flotas dibuja zonas con hexágonos y asigna conductor | Las fuentes no confirman que optimice dentro de cada grupo; solo ordena por grupos. RiderBiz puede mejorarlo |
| ID de parada | Cada parada recibe un ID corto (A1, A2… o 1, 2…). Tras confirmar no cambia aunque se reoptimice | RiderBiz no lo tiene: su clave es la dirección y el número visible es la posición en la ruta |
| Localizar el paquete | Por parada: ID del paquete, tamaño y tipo, y hueco del vehículo (delante, medio, detrás; izquierda, derecha; suelo, estante), por ejemplo «BLS». Foto del paquete opcional | Base del cambio P2, sin nombre. La foto, en E3, con etiqueta ilegible |
| Voz | El micrófono sirve para dictar direcciones. Las fuentes no confirman un asistente de voz para la carga | RiderBiz puede ir más lejos: anunciar el hueco al leer la etiqueta |
| Reoptimizar | «Actualizar» (solo coloca las paradas cambiadas) o «Reoptimizar» (todas); invertir ruta; añadir descanso | RiderBiz reoptimiza pendientes con aceptación explícita. Falta «solo colocar las nuevas» |
| Cambios masivos | Seleccionar dibujando o con pulsación larga y cambiar tipo, orden, hora o tiempo en parada; en flotas también estado, borrado y asignación | Base del cambio P3 |
| Estados | Entregada o fallida, con motivos (no está, no encuentro la dirección, sin aparcamiento, sin tiempo…). Prueba de entrega con firma, fotos y geoetiqueta; avisos al destinatario por email o SMS | RiderBiz tiene estados propios (entregado, ausente, recogido, no recogido, intentar más tarde, devolución al operador). La prueba de entrega y los avisos al destinatario quedan fuera: dependen de datos del destinatario y del operador |
| Cierre | Terminar ruta; historial; copiar paradas fallidas a una ruta nueva. Las fuentes no confirman un resumen automático al terminar | RiderBiz ya guarda resumen operativo y económico. Su problema es el número de toques |
| Batería | Modo ahorro: menos movimiento del mapa y de refrescos, brillo reducido cuando es seguro (solo Android según una de las fuentes) | Base del cambio P6 |
| Navegación | Navegación propia o externa (Google Maps, Waze, Apple Maps y otras); funciona sin red si la ruta está guardada | RiderBiz no hace navegación giro a giro (fuera de ADR-004) |
| Precios (USD/mes) | Conductor individual: gratis hasta 10 paradas por ruta, 9,99 sin ventanas ni voz ni localizador, 19,99 completo; 50 % de descuento anual. Flotas: 125 (1.000 paradas), 200 (2.000) y 1.000 (12.000), con coste por parada extra | Referencia de precio para el modelo económico de ADR-004 |

Puntos sin confirmar en fuentes oficiales: optimización dentro de un grupo dibujado, asistente de voz para la carga, motivos de fallo en la versión individual y resumen automático de cierre.

## 2. Estado actual de RiderBiz (código revisado el 30/11/2026)

- **Motor:** `NativeRouteEngine` → `LockedRouteOptimizationAdapter` → `VroomRouteOptimizationAdapter` + `OsrmDirectLegClient`, con puertos `http://127.0.0.1:3000/` y `:5000/` (`lib/features/workspace/native_route_engine.dart`). Solo calcula paquetes `pending` con coordenadas verificadas; nunca usa el centro del CP. La propuesta no se guarda hasta `accept()` y se invalida si cambia la carga (huella). Bloqueo por parada (`locked`), prioridad `urgent`, ventana verificada, tiempo de servicio `serviceSeconds` (60 s por defecto), tipo entrega o recogida.
- **Modelo:** `RoutePlan`, `OperationalStop`, `RouteTask`, `WalkingCluster` (existe en el modelo pero no se rellena desde la jornada), `RouteCandidate` con métricas y explicación.
- **Persistencia:** Drift/SQLite (`riderbiz_database`, `capture_assignment_database`, `postal_configuration_database`); la ruta aceptada en `AcceptedRouteStore`. Los trabajos de la jornada son mapas en `WorkspaceStore`.
- **Identidad de parada:** `ADDRESS:ES:CP:lugar:calle` (`approved_ocr_capture.dart`). Cambia al corregir la calle (`_restop`). El número que ve el repartidor es la posición en la ruta, que cambia al reoptimizar.
- **Zonas:** zonas de carga por localidad o municipio, elegidas en el mapa (arreglado hoy en otro hilo), con nombre tipo «A1». Es sectorización por destino, no hueco físico en la furgoneta.
- **Estados:** `pending`, `delivered`, `absent`, `collected`, `not_collected`, `rescheduled` y devolución al operador al cerrar (RB-REPARTO-025, RB-SIM-002). No existe `cancelled` en el flujo de jornada (sí en el modelo del motor).
- **Cierre:** «Revisar para cerrar jornada» abre una ventana por cada pendiente sin resolver y después la confirmación. Con 12 pendientes son 14 o más toques.
- **GPS:** `getPositionStream` con precisión alta y filtro de 10 m durante toda la jornada.
- **Voz:** no hay síntesis de voz ni dictado en `pubspec.yaml`.
- **Mapa:** `tile.openstreetmap.org` con atribución «© OpenStreetMap contributors · ODbL · Direcciones: CartoCiudad © IGN».

## 3. Bloqueos previos (cumplimiento y viabilidad)

| # | Hallazgo | Riesgo | Propuesta |
|---|---|---|---|
| B1 | VROOM y OSRM en `127.0.0.1` | En el móvil sin cable al Mac no hay motor: la optimización falla siempre en producción | Decidir el alojamiento antes de lanzar: servidor propio en la UE (VROOM + OSRM con datos OSM de España), sin nombres, con identificadores efímeros y sin registro de direcciones. Requiere contrato de encargado (art. 28 RGPD) con el hosting, región UE y actualización del registro de actividades. Es la decisión pendiente de ADR-004 |
| B2 | Teselas de `tile.openstreetmap.org` | La política de uso de esas teselas no permite uso intenso por apps comerciales ni descarga masiva; incumplir es un incumplimiento de licencia de servicio | Proveedor de teselas con contrato o teselas propias, manteniendo la atribución ODbL |
| B3 | ADR-003 dice que el nombre sirve para localizar el paquete | Contradice DEC-2026-008 (no se guarda ni se muestra el nombre). El localizador de P2 no puede usar el nombre | Actualizar ADR-003 para que remita a DEC-2026-008 y al hueco del vehículo como medio de localización |

## 4. Propuesta priorizada

### 4.0 Regla «misma finalidad, siempre mejor» (Danny, 30/11/2026)

Regla permanente para toda decisión que salga de esta actualización: cada función debe perseguir el mismo objetivo que la función de referencia, pero siempre tiene que ser mejor. «Mejor» significa menos tiempo, menos toques, menos datos personales o más fiabilidad, y se mide con el mismo criterio en la referencia y en RiderBiz. Un punto que no supere la referencia en su métrica no se instala; si ya está instalado y no la supera, se retira.

| Punto | Misma finalidad que la referencia | Por qué es mejor | Métrica para demostrarlo (referencia frente a RiderBiz) |
|---|---|---|---|
| P1 · ID fijo | Número de parada estable para buscar el paquete | Se asigna al leer la etiqueta, sin pulsar «confirmar»; sobrevive también a correcciones de dirección y a reintentos; no obliga a escribirlo en el paquete | Toques para obtener el ID (referencia: 1 confirmación; RiderBiz: 0). Cambios de ID en 100 reoptimizaciones y correcciones (objetivo: 0) |
| P2 · Hueco y voz | Saber dónde está el paquete en el vehículo | El hueco sale de la zona de carga, sin elegirlo a mano por paquete, y se anuncia por voz al leer: el repartidor no mira la pantalla para cargar | Toques por paquete para fijar el hueco (referencia: 1 o más; RiderBiz: 0). Segundos para localizar el paquete en la parada (objetivo: −30 %) |
| P3 · Varias paradas | Editar o resolver varias paradas a la vez | Además de editar, resuelve los paquetes de un portal en 2 toques y conserva el operador de cada paquete para la contabilidad | Toques para entregar 4 paquetes de un portal (objetivo: 2 frente a 4 o más) |
| P4 · Cierre | Terminar la ruta | Cierre en 3 toques con resumen económico por operador y purga de datos; la referencia no confirma un resumen al terminar | Toques de cierre con 12 pendientes (objetivo: 3) |
| P5 · Grupos | Ordenar la ruta por zonas que elige el conductor | Optimiza dentro de cada grupo y propone el orden de grupos; la referencia solo ordena por grupos | Minutos y km de la ruta frente a ordenar solo por grupos con las mismas paradas (objetivo: menor o igual en el 100 % de los casos de prueba y menor en la media) |
| P6 · Batería | Gastar menos batería en ruta | Funciona sin activarlo a mano y adapta el GPS a la distancia a la parada | Consumo en la ruta simulada de 4 h (objetivo: −25 %) y toques para activarlo (0 frente a 3 o más) |
| P7 · Tipos de parada | Ajustar el tiempo en parada | Tipos pensados para el reparto en España (portal con o sin ascensor, consigna…), asignables en bloque, y sin medir al trabajador | Desviación de la hora de fin (objetivo: menos de 15 min en 80 paradas) |
| E1 · Dictado | Añadir una dirección sin escribir | Solo como último recurso tras el OCR, en el propio móvil, y validada con el callejero (RB-DIR-001) | Segundos para dar de alta una dirección ilegible frente a escribirla |
| E3 · Foto | Reconocer el paquete a la vista | Miniatura sin datos legibles, borrado automático y sin análisis: misma ayuda con menos datos personales | Segundos para localizar el paquete con foto frente a sin foto; legibilidad de la etiqueta (objetivo: 0 de 9 legibles) |

Cada entrega de un punto incluye la medición de su métrica y el resultado en su documento de evidencias, sin datos personales.

Cada cambio respeta: la optimización nunca se aplica sola (se recomienda con una pregunta al terminar la lectura), no se obliga a escanear dos veces ni a reetiquetar, no se guarda ni se muestra el nombre, y todo cambio debe reducir tiempo al repartidor.

### P1 · ID de parada fijo (base de P2 a P5)

**Qué:** al guardar el primer paquete de una parada, RiderBiz le asigna un ID corto: la etiqueta de la zona de carga del vehículo y el número de lectura dentro de esa zona (por ejemplo «A1-07»). Sin zona, solo el número («07»). No cambia al reoptimizar, al corregir la dirección, al reintentar ni al mover la parada a otro grupo. Los paquetes de la misma parada comparten ID; si hay varios, se añade un sufijo de bulto («A-07·2»).

**Por qué reduce tiempo:** el repartidor busca «A-07» en la carga y en la pantalla en vez de leer la calle. Es la referencia común para la voz, el mapa, la lista y el cierre.

**Diseño (implementado el 30/11/2026):** campos `stopCode` y `stopPiece` en el trabajo de la jornada, asignados en la misma escritura que guarda la carga (`stop_code.dart`, `WorkspaceStore._stampStopCodes`), con contador por zona y jornada que nunca retrocede. Un paquete reprogramado a otra jornada recibe un ID nuevo. Se muestra en «Siguiente paquete», en la tarjeta del paquete y en Pendientes. El mapa queda para P5. La clave técnica de dirección sigue existiendo para agrupar y para el motor; `stopCode` es solo la etiqueta humana. Se borra al cerrar la jornada con el resto de datos temporales (ADR-003).

**Escribir el ID en el paquete es opcional** y nunca obligatorio (principio de no reetiquetar).

**Criterios de aceptación:**
- El ID no cambia en 100 de 100 reoptimizaciones, correcciones de calle y deshacer corrección (prueba de regresión).
- Dos paquetes a la misma dirección (8212 y 9957) comparten ID con sufijo 1 y 2; releer el 8212 no crea un tercero.
- Ningún ID se repite en la misma jornada; tras cerrar la jornada el contador se reinicia.
- El ID no contiene datos del destinatario ni del código del paquete (DEC-2026-009).

### P2 · Hueco en la furgoneta y voz durante la lectura (orden de carga visual)

**Qué:** cada zona de carga se asocia a un hueco físico del vehículo, definido una vez en el editor de vehículo (por ejemplo delante, medio o detrás; izquierda o derecha; suelo o estante). Al guardar una etiqueta, RiderBiz dice en voz alta y muestra en grande: «A siete. Detrás izquierda, estante». El repartidor coloca el paquete sin mirar la pantalla. Durante el reparto, la tarjeta de la parada muestra ID, hueco, operador y dirección (nunca el nombre).

**Orden de carga visual:** al terminar la lectura, junto a la pregunta de optimizar, una miniatura de la furgoneta colorea los huecos en el orden en que se vaciarán con la ruta recomendada. Es informativa: no pide recolocar nada.

**Voz:** síntesis de voz del propio teléfono (Android TextToSpeech) con voz instalada en el dispositivo, para que el texto no salga del móvil. Se puede silenciar con un toque y respeta el modo silencio. No se lee la dirección completa en voz alta por defecto (solo ID y hueco), para no difundir datos en un espacio público.

**Implementado (30/11/2026):** el ID se reserva al guardar la etiqueta (`reserveStopCode`), el hueco sale del dibujo de la zona en el editor de vehículo (`load_announcement.dart`) y la voz es el TextToSpeech de Android (`RiderVoice.kt`), activa cuando el sonido de la app está activado. Se dice y se muestra «A1-07 · Delante izquierda» bajo la cámara. Corrección del 1/12/2026 tras la prueba de Danny (cuatro etiquetas de la misma dirección anunciadas 1, 2, 3, 2): al leer, dos etiquetas son la misma parada si coinciden CP, localidad y portal y la calle difiere en 2 letras como máximo (margen de DEC-2026-004); cada paquete nuevo recibe su número de pieza, que se conserva en la jornada. La voz empieza por la zona («a, 1. Paquete 2. Delante izquierda.») porque tras «Zona» la «a» se perdía. Pendiente: miniatura de orden de carga junto a la pregunta de optimizar.

**Por qué reduce tiempo:** elimina el segundo vistazo a la etiqueta al cargar y la búsqueda del paquete en cada parada. Encaja en la ventana de 06:00 a 09:00.

**Decisiones afectadas:** es ADR-010 (sectorización del vehículo, planificado) y la parte de voz de ADR-008 (planificado). Propongo abrir ADR-010 con este diseño y limitar ADR-008, por ahora, a voz de salida sin micrófono.

**Criterios de aceptación:**
- Con la cámara fija, el aviso de voz empieza en menos de 500 ms tras el guardado y no alarga el objetivo de 2 a 5 s de lectura (RB-OCR-039).
- En una prueba de 30 paquetes en el Samsung, el tiempo de localizar un paquete en la parada baja al menos un 30 % frente a la versión actual (medido con cronómetro, sin datos personales en el registro).
- Ninguna pantalla, voz, registro ni diagnóstico contiene el nombre ni el código del paquete.
- Funciona sin conexión.

### P3 · Cambiar varias paradas a la vez

**Qué:** pulsación larga en la lista o lazo en el mapa para seleccionar paradas. Acciones disponibles: fijar o soltar posición, prioridad urgente, mover a un grupo (P5), «Intentar más tarde» y «Entregado / Recogido». En la parada actual, un botón «Entregar los N de este portal» resuelve todos los paquetes de ese portal con un toque.

**Implementado, primera parte (1/12/2026):** botón «Entregar los N · A-01» en la hoja de la parada para 2 o más entregas pendientes del mismo portal (nunca de toda la calle), con una confirmación que muestra cuántos paquetes hay de cada operador; se guardan en una sola escritura (`recordWorkResults`). Quedan para la segunda parte la selección múltiple con pulsación larga o lazo, fijar, prioridad y mover a grupo.

**Cumplimiento:** «Entregado» en bloque solo se ofrece para paquetes de la misma parada o seleccionados uno a uno, y pide una confirmación que dice cuántos paquetes y de qué operadores. Un registro falso de entrega afectaría a la facturación al operador. Cada paquete conserva su propio evento y su operador para la contabilidad.

**Criterios de aceptación:**
- Entregar 4 paquetes del mismo portal pasa de 4 o más toques a 2 (botón y confirmación).
- Un fallo de guardado en uno deja todos sin cambiar (escritura atómica, como RB-REPARTO-025).
- El recuento por operador e ingresos coinciden con los de la entrega uno a uno.

### P4 · Cierre de jornada en 3 toques o menos

**Qué:** «Revisar para cerrar» abre una sola hoja con el resumen agrupado: entregados, recogidos, intentar más tarde y nunca intentados, por operador. La acción principal es «Devolver N pendientes al operador y cerrar». Toque 1: Revisar para cerrar. Toque 2: Devolver y cerrar. Toque 3: Confirmar. Quien quiera marcar alguno como entregado entra en «Revisar uno a uno», que es la ventana actual.

**Cumplimiento:** la acción por defecto es la conservadora (devolver al operador, sin ingresos). Nunca se marca nada como entregado por defecto. Se mantiene la purga de datos al cerrar (ADR-003) y el informe sin nombres ni direcciones (RB-SIM-002).

**Criterios de aceptación:**
- Con 0 pendientes: 2 toques. Con 12 pendientes: 3 toques (hoy 14 o más).
- Repetir la petición no crea otro cierre ni duplica devoluciones.
- El resumen se guarda antes de mostrarse; la ubicación se detiene al cerrar.

### P5 · Grupos dibujados en el mapa y optimizar dentro de cada grupo

**Qué:** en el mapa de la ruta, el repartidor rodea paradas con el dedo para crear grupos de hoy. Por defecto, las zonas de carga ya son grupos (sectorización preferente, no rígida). Al optimizar, RiderBiz recomienda el orden de los grupos y optimiza dentro de cada uno; el repartidor puede arrastrar el orden de los grupos. Las paradas sin grupo se colocan donde menos tiempo añaden. Así mejora la referencia, que solo ordena por grupos.

**Diseño técnico:** el puerto ya admite paradas bloqueadas y grupos peatonales (`WalkingCluster`). Se resuelve con una llamada al motor por grupo, encadenando el fin de un grupo con el inicio del siguiente, más una llamada para el orden de grupos. No cambia el dominio ni el proveedor (ADR-004, apartado 10).

**Regla que se mantiene:** el resultado es una propuesta con la pregunta habitual; no se aplica solo.

**Criterios de aceptación:**
- Con 80 paradas en 4 grupos, el cálculo no supera 10 s en el servidor de prueba.
- Ninguna parada de un grupo aparece intercalada en otro.
- La propuesta muestra minutos y kilómetros frente al orden actual (ADR-004, 6.3).

### P6 · Ahorro de batería

**Qué:** ajustes automáticos sin opción que configurar:
- GPS en precisión equilibrada y filtro de 30 m mientras se conduce lejos de la próxima parada; precisión alta solo a menos de 300 m de ella o al pulsar «Estoy aquí».
- GPS parado cuando la app pasa a segundo plano (no hay ejecución en segundo plano en V1, ADR-008).
- El mapa se redibuja solo al cambiar de parada o al moverse más de 50 m; sin animaciones continuas con movimiento reducido.
- Aviso único si la batería baja del 20 %.

**Criterios de aceptación:**
- En la ruta simulada de 4 horas en el Samsung, el consumo de la app baja al menos un 25 % frente a la versión actual (medido con las estadísticas de batería de Android).
- La llegada a la parada se detecta igual que ahora en la batería de pruebas.

### P7 · Tipos de parada con tiempo de servicio

**Qué:** tipos fijos y pocos: portal con escalera, portal con ascensor, buzón o recepción, empresa, consigna o punto de recogida, recogida. Cada uno con un tiempo por defecto editable por el repartidor. Se puede asignar a varias paradas a la vez (P3). El tipo se recuerda por dirección solo durante la jornada.

**Cumplimiento:** el tiempo real por parada no se mide ni se comparte con el empleador (control laboral, art. 20.3 ET y art. 87 a 91 LOPDGDD); solo es una estimación para calcular la hora de fin.

**Criterios de aceptación:**
- La hora de fin estimada se desvía menos de 15 minutos en una jornada simulada de 80 paradas.
- Cambiar el tipo no aplica una optimización: solo actualiza la estimación.

## 5. En evaluación (no se implementan sin revisión RGPD)

Actualizado el 30/11/2026 con las decisiones de Danny sobre la foto del paquete y el paso de paradas.

### E1 · Dictar direcciones (solo dirección, nunca nombre)

Útil para un paquete sin etiqueta legible. El reconocimiento de voz estándar de Android puede enviar el audio a servidores de Google, lo que es un tratamiento por un tercero con posible transferencia internacional. Solo es aceptable con reconocimiento en el dispositivo (Android 13 o superior, modo sin conexión) y con el resultado pasando por la misma validación de calle, portal y CP que el OCR (RB-DIR-001). Si el texto dictado contiene algo que parece un nombre, se descarta. Valor esperado bajo frente al OCR: propongo medir primero cuántas etiquetas acaban en «Corrige dirección».

### E2 · Pasar paradas por QR

**Decisión de Danny (30/11/2026): pendiente hasta hacer pruebas reales** con los repartidores del piloto, para ver cómo implementarlo según sus necesidades. No se diseña ni se implementa antes.

Condiciones legales que ya se saben y que cualquier diseño tendrá que cumplir: pasar direcciones a otra persona es una comunicación de datos personales. El responsable de esos datos es el operador, así que el repartidor solo puede pasarlas con su autorización o cuando el receptor trabaja en el mismo encargo. Mínimos: base jurídica documentada por operador; solo dirección, CP, operador e ID (sin nombre ni código); transmisión directa entre móviles sin servidor; caducidad al cerrar la jornada; información a los afectados a través del operador; y registro en el RAT.

### E3 · Foto del paquete solo para identificarlo

**Decisión de Danny (30/11/2026):** la foto sirve solo para reconocer el paquete. Danny aceptó las condiciones de esta sección el mismo día; falta la comprobación de legibilidad con las 9 etiquetas y su turno de instalación. No se usa para sacar datos, y se borra al cerrar la jornada como el resto de datos.

**Aviso de cumplimiento:** aunque sea temporal, una foto en la que se lee la etiqueta guarda el nombre y la dirección del destinatario. Es un tratamiento de datos personales (art. 4.2 RGPD) y, tal como está hoy, choca con DEC-2026-008 («el nombre nunca se guarda») y con la norma de no registrar etiquetas en claro. Para que encaje sin modificar DEC-2026-008, propongo que la foto **no permita leer la etiqueta**:

| Requisito | Cómo se cumple |
|---|---|
| Minimización (art. 5.1.c y art. 25 RGPD) | Se guarda solo una miniatura pequeña (unos 240 px de lado, calidad baja) que deja ver la forma, el color, el tamaño y el tipo de embalaje, pero no el texto de la etiqueta. El original a resolución completa nunca se escribe en disco: se reduce en memoria y se descarta. Antes de aprobarlo hay que probar con las 9 etiquetas reales que ningún texto se puede leer en la miniatura. |
| Limitación de la finalidad (art. 5.1.b) | Solo se muestra en la tarjeta de la parada. No se aplica OCR, reconocimiento de texto ni ningún análisis. No sale del móvil, no se exporta y no aparece en informes, CSV, diagnósticos ni copias de seguridad. |
| Conservación (art. 5.1.e y ADR-003) | Se borra en cuanto el paquete queda resuelto (entregado, recogido o devuelto al operador) y, como máximo, al cerrar la jornada. Al abrir la app se borran las que hayan quedado de jornadas anteriores (igual que `purgePieceKeys`). |
| Seguridad (art. 32) | Se guarda en el almacenamiento privado de la app, fuera de la galería y excluido de la copia de seguridad de Android. No se puede compartir desde la app. |
| Base jurídica e información (art. 6 y art. 13-14) | La base es la misma con la que el repartidor trata la etiqueta para entregar el paquete (el encargo del operador). La política de privacidad de RiderBiz, que sigue pendiente, debe mencionar la miniatura, su finalidad y su borrado. En una flota, el empleador no ve las fotos. |
| EIPD | No parece obligatoria si la etiqueta no se puede leer. Basta con dejar constancia de esta valoración en el RAT. Si la miniatura dejara leer la etiqueta, haría falta revisar DEC-2026-008 y valorar una EIPD antes de seguir. |
| Permisos de la tienda | Usa la cámara que ya tiene la app. No necesita permisos de galería ni de almacenamiento. |

**Regla de tiempos:** la foto no puede añadir un paso fijo a la lectura. Propongo que sea un toque opcional («Foto») en la tarjeta del paquete y que se mida si ahorra tiempo frente al hueco y el ID de P1 y P2. Si no lo ahorra, se retira, como se hizo con el código de barras (DEC-2026-009).

**Criterios de aceptación:** ninguna de las 9 etiquetas reales es legible en la miniatura (revisión visual por Danny, con registro solo de sí o no); no queda ninguna foto en disco después de resolver o cerrar (prueba automática); no hay OCR sobre la foto (prueba de código); y la lectura sigue entre 2 y 5 s.

## 6. Descartadas

| Idea | Motivo |
|---|---|
| Códigos de portal o de acceso | Dato de seguridad del destinatario vinculado a una dirección; no es mínimo y su filtración tiene impacto alto. Contrario a la minimización (art. 5.1.c RGPD) |
| Prueba de entrega con fotos y firma, avisos al destinatario | Dependen de datos y canales del destinatario y del operador. Fuera de V1 y contrarios a «ningún flujo crítico depende del teléfono o email del destinatario» |
| Optimización continua o automática | ADR-004 6.4 y DEC-2026-001 |

## 7. Conflictos con decisiones previas

| Decisión | Conflicto | Resolución propuesta |
|---|---|---|
| ADR-003 | Usa el nombre para localizar paquetes | Remitir a DEC-2026-008 y a P2 (bloqueo B3) |
| ADR-004 (PROPUESTO) | No elige proveedor ni alojamiento; P5 necesita el motor en un servidor | Cerrar la prueba técnica y decidir hosting en la UE antes de P5 (bloqueo B1) |
| ADR-008 (planificado) | La voz depende de él | Separar voz de salida (P2, sin micrófono) de dictado (E1) |
| ADR-010 (planificado) | P2 es sectorización del vehículo | Abrir ADR-010 con el diseño de huecos |
| DEC-2026-009 | El código del paquete no se muestra | P1 usa un ID propio, nunca el código |
| DEC-2026-008 | Una foto legible de la etiqueta guardaría el nombre | E3 solo guarda una miniatura en la que no se puede leer la etiqueta; si no se consigue, hay que revisar DEC-2026-008 antes |
| RB-REPARTO-025 | Cierre con una ventana por pendiente | P4 la sustituye por una hoja con acción por defecto; la ventana uno a uno se conserva como opción |
| DEC-2026-001 (no reetiquetar) | La referencia pide escribir el ID en el paquete | En RiderBiz es opcional; la voz y el hueco sustituyen al rotulado |

## 8. Orden de entrega propuesto

1. Bloqueos B1 a B3 (decisión de Danny; no son instalaciones de la app salvo B2).
2. P1 · ID fijo. 3. P2 · hueco y voz. 4. P3 · varias paradas. 5. P4 · cierre en 3 toques. 6. P6 · batería. 7. P5 · grupos (requiere B1). 8. P7 · tipos de parada.

Cada paso: requisito, criterios de este documento, implementación, batería RB-QA-001, instalación en el Samsung RF8M204LPGA, métrica frente a la referencia (regla 4.0) y aprendizaje.

## 9. Orden aproximado en el móvil sin motor (aprobado por Danny el 2/12/2026)

Mientras B1 siga aplazado, si el móvil no alcanza el motor del Mac (VROOM + OSRM), propone él mismo un orden: distancias en línea recta por un factor de calle de 1,3, vecino más próximo y mejora 2-opt, respetando las paradas fijadas y poniendo primero las urgentes (`local_approximate_route_adapter.dart`). La pregunta de optimizar avisa: «Orden aproximado calculado en el móvil, sin calles ni tráfico». No se dibuja trazado de calles. No sale ningún dato del teléfono.

Medición del 2/12/2026 con paradas sintéticas, cronometrando las dos rutas sobre las mismas calles de OSRM: el orden aproximado tarda un 17 % más que VROOM con 60 paradas (164 frente a 140 min), un 18,4 % más con 80 (218 frente a 184) y un 16,6 % más con 120 (239 frente a 204). Calcula 120 paradas en menos de 1 s en el móvil. Se probó además mover tramos de 1 a 3 paradas (Or-opt) y se descartó: no mejoraba en calles y era 4 veces más lento.

Para arrancar el motor del Mac: `tools/route-optimization/arrancar_motor_movil.sh`.

## 10. Botón de entrega por piso (Danny, 2/12/2026)

El botón de entrega en un toque agrupa por portal y por piso: «Entregar los 8 al 1D», un botón por cada piso con 2 o más paquetes, y «Entregar los N · Portal 7» cuando la etiqueta no trae piso. Un piso dudoso («10» o «1D») nunca entra en el botón. Danny rechazó el botón «todo el portal» para conserjería: ese registro se hace en la app del operador. Batería RB-QA-001 superada (`deliver_stop_test.dart`). Instalado en el Samsung junto con la build del hilo de lectura; **probado y aprobado por Danny el 2/12/2026** (mensaje cmsg_01NWyCGge5rcZj482Kj2hqETRrU6EJMcxbHWgLWJmFrqHQ). Métrica frente a la referencia: 8 paquetes del mismo piso en 2 toques (antes 16); Spoke no ofrece entrega en bloque por piso en su documentación pública.

## 11. P4 · Cierre de jornada en una ventana (2/12/2026)

Implementado en el árbol: «Finalizar jornada» abre una sola ventana con entregados, recogidos y los servicios sin efectuar por operador. La acción principal es «Devolver N y cerrar» (o «Cerrar jornada» si no queda nada); «Revisar uno a uno» conserva la revisión anterior. Las devoluciones se guardan en una sola escritura (`returnWorkJobsToOperator`) antes del cierre. Nunca se marca nada como entregado por defecto. Métrica: 2 toques con 0 o 12 pendientes (antes 14 o más; objetivo 3). Batería RB-QA-001 superada. Pendiente: instalación coordinada con el hilo de lectura (TEXT_TRACKING=false) y prueba de Danny.

