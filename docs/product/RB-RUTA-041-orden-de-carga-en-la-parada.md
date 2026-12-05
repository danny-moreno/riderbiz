# RB-RUTA-041 · Orden de carga visual y anuncio de la próxima parada

- Estado: **aprobado por Danny (03/12/2026) e implementado**; los tres cambios probados por Danny en el móvil (03/12/2026).
- Origen: punto 1 de la lista de tareas pendientes de Danny (30/11/2026), inspirada en la referencia (Spoke). Regla RB-RUTA-040 §4.0: misma finalidad, siempre mejor y medido.
- Relacionado: RB-RUTA-040 P1 y P2 (instalados), DEC-2026-001, DEC-2026-003, DEC-2026-006, DEC-2026-008, DEC-2026-009.
- Diseño: `03_UX_UI_DESIGN/05_Prototypes/RB-UI-RUTA-041-observaciones-y-proxima-parada_propuesta_v2_2026-12-03.png`.

## Decisión de Danny sobre la v1 (03/12/2026)
La altura por zona (Suelo, Estante) **no se hace**. Lo que ya hay lo resuelve: la identificación y el nombre de cada zona son libres («estantería», «contenedor 1»…) y el repartidor los adapta a su furgoneta. En su lugar pidió tres mejoras.

## 1. Texto vertical en las zonas alargadas del dibujo de la furgoneta
**Problema:** en una zona alta y estrecha, como «estantería», el nombre sale en horizontal y pequeño.
**Requisito:** cuando una zona es al menos 1,6 veces más alta que ancha y el nombre no cabe en horizontal, el texto va en vertical, a lo largo de la zona y más grande. Se aplica en el editor de vehículo y en cualquier dibujo de la furgoneta.
**Criterio:** un nombre de hasta 12 caracteres se lee entero en una zona alargada, con al menos 16 px de letra en un móvil de 360 dp. Sin toques nuevos.

## 2. Botón «Observaciones» en la ventana «Leído»
**Problema:** hoy las observaciones del paquete solo se pueden añadir durante el reparto (casilla «Añadir observaciones» en la tarjeta de la parada). En la lectura, que es cuando el repartidor ve el paquete, no hay forma de anotarlo.
**Requisito:** la ventana «Leído · <operador>» lleva, arriba a la derecha, un botón de icono de 48 dp (una nota con líneas), sin texto (Danny, 03/12/2026). TalkBack lo anuncia como «Observaciones del paquete». Abre una hoja con etiquetas de un toque (Voluminoso, Frágil, Pesado, Bolsa, Sobre) y un campo opcional de 60 caracteres. Se guarda en el mismo campo que ya existe en el paquete. La lectura no se detiene: la cámara sigue y el siguiente paquete se puede leer al cerrar la hoja.
**Criterio:** 2 toques (Observaciones → Voluminoso) y se cierra sola al elegir la etiqueta. 0 toques si no se usa: no añade ningún paso fijo a la lectura.

## 3. Anuncio de la próxima parada al arrancar
**Problema:** al salir de una parada, el repartidor tiene que mirar la pantalla para saber cuántos paquetes lleva a la siguiente y si alguno es especial.
**Requisito:** cuando la furgoneta se pone en marcha después de terminar una parada, el móvil dice, sin tocar nada:
«Próxima parada, A 1. Tienes 3 entregas. Uno es voluminoso.»
- Cuenta entregas y recogidas por separado («Tienes 2 entregas y 1 recogida»).
- Lee las etiquetas de observaciones agrupadas («Dos son voluminosos») y, si hay, el texto libre de 60 caracteres.
- Se dice una vez por parada.

**Cómo se detecta el movimiento:** con el GPS que la app ya usa durante el reparto, sin permisos nuevos. Se considera que arranca cuando la velocidad supera 10 km/h durante 3 segundos, o cuando se aleja más de 50 m de la parada que acaba de terminar. No se usa el sensor de actividad (necesitaría el permiso «Actividad física» de Android) ni la ubicación en segundo plano: solo funciona con RiderBiz abierta, como el resto del reparto.
**Voz:** la síntesis de voz del propio móvil (la misma de P2), con el sonido de la app activado y respetando el modo silencio.
**Criterio:** el anuncio suena antes de llegar en al menos el 95 % de las paradas de una jornada de prueba, sin ningún toque. Diagnóstico `REAL_FLOW stage=next_stop_announced` con el ID de la parada, la hora y el número de paquetes, sin direcciones ni observaciones.

## 4. Mejor que la referencia
| Medida | Referencia | RiderBiz (objetivo) |
|---|---|---|
| Toques por paquete para indicar dónde va | 1 o más al escanear | 0 (sale de la zona) |
| Saber cuántos paquetes y cuáles son especiales en la siguiente parada | Mirar la pantalla | 0 toques y sin mirar: se dice al arrancar |
| Anotar «voluminoso» al cargar | Varios toques en la ficha del paquete | 2 toques en la ventana «Leído», sin parar la lectura |
| Segundos desde que se abre la parada hasta «Entregado» | Se medirá en una jornada sin esta función | −20 % con la función, en la misma ruta tipo |

Si no se alcanza el objetivo, se retira (RB-RUTA-040 §4.0).

## 5. Impacto en tiempos
- Lectura: 0 toques más si no se usan las observaciones; 2 si se anota algo.
- Reparto: menos miradas al móvil y menos sorpresas en la parada (el voluminoso se prepara antes de bajar).
- Furgoneta: ningún cambio de configuración.

## 6. Revisión legal (DEC-2026-006)
- **Observaciones (texto libre):** es el único riesgo. El campo es para el paquete, no para el destinatario. Medidas: etiquetas de un toque para los casos habituales; texto limitado a 60 caracteres; aviso «Solo sobre el paquete. No escribas nombres ni teléfonos»; la voz no lee un texto libre que contenga 6 o más cifras seguidas o una «@», y en su lugar dice «tiene una observación». Las observaciones ya se borran al resolver el paquete y no salen en el informe ni en el CSV (`withoutRecipient`). Se guardan solo en el móvil. Base jurídica: interés legítimo del repartidor en organizar su propio trabajo; minimización (art. 5.1.c RGPD).
- **Voz en la calle:** dice solo ID de parada, número de paquetes y observaciones del paquete; nunca dirección, nombre ni código del paquete (DEC-2026-008 y DEC-2026-009).
- **Seguridad vial (Reglamento General de Circulación, art. 18.2):** el anuncio sustituye a mirar la pantalla al arrancar y nunca pide tocar el móvil con el vehículo en marcha.
- **Ubicación:** se usa la que la app ya pide para el reparto, solo en primer plano. Sin ubicación en segundo plano ni permiso de actividad física, que exigirían permisos nuevos y la revisión de Google Play.
- **Accesibilidad (Ley 11/2023, EN 301 549):** lo que se dice también se muestra en la tarjeta «Siguiente paquete»; el texto vertical mantiene el contraste y TalkBack lo lee en horizontal.
- **Permisos y licencias:** ninguno nuevo; la síntesis de voz es un servicio del sistema.

## 7. Decisiones para Danny
1. ¿Apruebas las tres mejoras (texto vertical, icono de observaciones en «Leído» y anuncio al arrancar)?
2. ¿Te valen las etiquetas Voluminoso, Frágil, Pesado, Bolsa y Sobre, o cambias o añades alguna?
3. ¿Te vale la frase «Próxima parada, A 1. Tienes 3 entregas. Uno es voluminoso.», o prefieres otra?

## 8. Implementación (03/12/2026)
- Cambio 1: `VanPainter.verticalCaption` (vehicle_illustration.dart). Probado por Danny.
- Cambio 2: `parcel_observations.dart` (icono de 48 dp sin texto, hoja de etiquetas y texto de 60 caracteres); `WorkspaceStore.setCaptureObservation` guarda por captura y pasa al paquete al importar la lectura; la copia por captura se borra al importar y al cerrar la jornada. Ajustes de Danny: la tarjeta del paquete en la ruta muestra solo la observación elegida, en una línea de 17 px en negrita bajo «Observaciones», con el desplegable cerrado.
- Cambio 3: `next_stop_announcement.dart` (`nextStopAnnouncement` y `DepartureWatch`). La frase usa «á» para la letra de zona porque la voz del Samsung leía «A» como «af» (RB-RUTA-040 P2). La tarjeta «Siguiente paquete» escribe lo mismo («· 1 voluminoso»). Solo con ruta ordenada y el sonido de la app activado. Diagnóstico `REAL_FLOW stage=next_stop_announced packages=N notes=N`.
- Tests: `vehicle_caption_test.dart`, `reading_observations_test.dart`, `next_stop_announcement_test.dart`. Suite completa 1386 y batería RB-QA-001 superadas.
- Prueba del cambio 3 (03/12/2026): Danny confirma que el aviso de la siguiente parada fue correcto. Registro: 1 anuncio (`packages=3 notes=1`), sin errores. Pendiente: medir en una jornada real el porcentaje de paradas anunciadas antes de llegar (objetivo ≥ 95 %) y los segundos por parada (objetivo −20 %).
