# RB-RUTA-042 · Una parada, varios portales a pie (alternativa a agrupar paradas)

- Estado: **v7: regla automática primero; agrupar y desagrupar a mano son opcionales** (03/12/2026). Danny aprobó sustituir P5 por esta función. Sin código.
- Origen: idea de Danny del 03/12/2026 como alternativa al punto 3 de su lista («agrupar paradas dibujando en el mapa», RB-RUTA-040 P5).
- Relacionado: RB-RUTA-040 (P1, P3 por piso, P5), RB-RUTA-041 (anuncio al arrancar), ADR-011 (geocodificación), DEC-2026-001, DEC-2026-003, DEC-2026-006.

## 1. Problema
Ejemplo de Danny: Calle Ulzama, impares del 1 al 17 y pares del 2 al 6. Hay entregas en los portales 1, 3, 11 y 17. Hoy cada portal es una parada (la parada es calle + portal), así que la ruta pide cuatro paradas con la furgoneta. En la calle no se puede aparcar en cada portal: el repartidor para una vez cerca del 3 y va andando. La app no lo sabe: le sigue llevando al 11 como si fuera otra parada, el anuncio dice «Próxima parada» cuando está a 30 m, y la cuenta de paradas no refleja el trabajo real.

## 2. ¿Mejora la idea de Danny al agrupado dibujado en el mapa?
| | Grupos dibujados en el mapa (P5) | Portales a pie (idea de Danny) |
|---|---|---|
| Qué resuelve | Repartir por áreas que el repartidor elige | El caso diario: varios portales cercanos de la misma calle con una sola parada de la furgoneta |
| Toques | Dibujar cada grupo: unos 4 a 6 toques por grupo, cada jornada | 0 si se acepta la recomendación; 1 para separar un portal |
| Quién decide | El repartidor, a mano | RiderBiz recomienda y el repartidor acepta o separa |
| Requisitos | Optimizar dentro de cada grupo exige el motor alojado (bloqueo B1, aplazado) | Solo las coordenadas de portal que ya hay; funciona con el motor del Mac o sin motor |
| Riesgo | Bajo | Agrupar portales mal situados: se evita no agrupando nunca posiciones aproximadas |

**Conclusión:** la idea de Danny mejora el objetivo de agrupar paradas en el caso que más tiempo cuesta, sin toques y sin depender del motor alojado. Recomiendo **sustituir P5 por esta función** y dejar el dibujo de grupos para más adelante, solo si las pruebas muestran que hace falta.

## 3. Requisito
1. **Cuándo son «cercanos»:** dos o más paradas consecutivas de la ruta en la misma calle, el mismo CP y la misma localidad, con posición de portal (nunca con «posición aproximada»), y a no más de:
   - **60 m** en línea recta del portal donde se aparca, si están en el mismo lado (misma paridad: impares con impares, pares con pares);
   - **25 m** si hay que cruzar al otro lado (paridad distinta).
   Con 60 m, ida y vuelta andando son unos 90 s, menos que arrancar, mover la furgoneta y volver a parar. Los umbrales se ajustan con la medición (punto 5).
2. **Dónde aparcar:** RiderBiz propone el portal del grupo que deja menos metros andando en total (en el ejemplo, el 3 para los portales 1, 3 y 11). El 17 queda fuera si está a más de 60 m y sigue siendo otra parada.
3. **Cómo se recomienda (el repartidor manda):**
   - En la pregunta de optimizar, una sola línea: «3 portales a pie en 1 parada · Revisar», igual que la línea de calles corregidas. Si optimiza, se aplica; con «Revisar» ve los grupos y puede quitar un portal con un toque.
   - En el reparto, la tarjeta «Siguiente paquete» muestra «Aparca cerca del 3 · A pie: 1 · 3 · 11» y un botón «Separar» por si ese día no le conviene.
   - El anuncio al arrancar (RB-RUTA-041) dice: «Próxima parada, á, 1. Aparca cerca del 3. A pie: 1, 3 y 11. Tienes 4 entregas.»
   - Nunca cambia el orden de la ruta por sí sola: une paradas que ya iban seguidas o que el repartidor acepta al optimizar.
4. **En la parada:** se usa la tarjeta de siempre, con los paquetes ordenados por portal. «Entregar los N» (P3) sigue funcionando por piso dentro de cada portal.
5. **Lo que no hace:** no recomienda parar en doble fila ni en ningún sitio prohibido. Solo indica junto a qué portal conviene aparcar.

## 4. Mejor que la referencia (criterios medibles)
| Medida | Grupos dibujados a mano (P5, como en la referencia) | Objetivo RiderBiz |
|---|---|---|
| Toques para agrupar portales cercanos | 4 a 6 por grupo | 0 (1 para separar un portal) |
| Paradas de la furgoneta en el ejemplo de Danny | 4 | 2 (1·3·11 y 17) |
| Segundos de la jornada en calles con portales agrupados | Se medirá sin la función | −15 % con la función |
| Grupos con un portal mal situado | — | 0: nunca se agrupa una posición aproximada |

Medida: `REAL_FLOW stage=walk_group stops=N` (número de portales y distancia máxima, sin direcciones) y la hora de cada «Entregado» para calcular los segundos por parada antes y después.

## 5. Datos y precisión
- Las coordenadas de cada portal ya existen: salen de la geocodificación de ADR-011 (mapa del móvil y, si falla, CartoCiudad con calle, portal y CP).
- Si un portal tiene «posición aproximada» (solo la calle), no se agrupa: la distancia sería inventada (regla de calidad: no ocultar la incertidumbre).
- La paridad sale del número de portal leído en la etiqueta. Un portal sin número (por ejemplo «s/n») no se agrupa.

## 6. Revisión legal (DEC-2026-006)
- **Tráfico:** el Reglamento General de Circulación (art. 94) prohíbe parar y estacionar en doble fila, salvo las excepciones que fije cada ordenanza municipal. RiderBiz no puede recomendar ni normalizar la doble fila. Por eso el texto dice «Aparca cerca del 3» y no «para en doble fila». Las ordenanzas de carga y descarga de cada ciudad son responsabilidad del repartidor; la app no las conoce.
- **Seguridad del peatón:** cruzar a la otra acera solo se propone con 25 m o menos, y nunca se dice «cruza».
- **RGPD:** no hay datos nuevos. Se usan las coordenadas de portal que ya calcula la ruta. La voz no dice la calle ni el nombre, solo el ID de parada y los números de portal, que ya se muestran en la tarjeta. No hay transferencias ni permisos nuevos.
- **Licencias:** CartoCiudad (IGN, CC BY 4.0) y el mapa ya se atribuyen en la pantalla de reparto.

## 7. Decisiones para Danny
1. ¿Sustituimos P5 (grupos dibujados) por «portales a pie»?
2. ¿Te valen 60 m en el mismo lado y 25 m cruzando para empezar, ajustándolos con la medición?
3. ¿Te vale cómo se recomienda (línea en la pregunta de optimizar, «Separar» en la tarjeta y la frase del anuncio)?

## 8. v2 · Soluciones a las tres deficiencias (03/12/2026)
Danny aprobó que «portales a pie» sustituya a los grupos dibujados (P5) y pidió resolver tres deficiencias. Cada solución se ha comprobado con lo que hay hoy en el código y en los datos.

### Lo que hay hoy (comprobado)
- En el móvil, el callejero de CartoCiudad (`assets/geo/callejero_31.json`) tiene, por CP, el tipo y el nombre de cada vía y los rangos de portales por acera (por ejemplo impares 1-21, pares 2-38). **No tiene la forma de las calles** (sin geometría).
- El motor de rutas del Mac (OSRM con el mapa de Navarra de OpenStreetMap) sí tiene la red de calles, pero con perfil de coche y solo en el Mac (bloqueo B1: no hay motor en el móvil ni alojado).
- Cada parada tiene la coordenada de su portal (ADR-011) o «posición aproximada» si solo se encontró la calle.

### D1 · Solo une portales de la misma calle
**Propuesta inicial:** distancia a pie real con el callejero (esquinas, plazas, paralelas).
**Validación:** no es posible en el móvil, porque el callejero no tiene la forma de las calles; una línea recta entre calles distintas puede atravesar una manzana entera. La distancia a pie real necesita una red de calles con perfil a pie (OSRM foot), que hoy solo podría estar en el Mac.
**Solución ajustada:**
- **Fase 1 (ya):** misma calle, con línea recta (a lo largo de una calle es una buena aproximación) y tope de **3 portales o 120 m** a pie por grupo. Esquinas y plazas: solo si los dos portales comparten CP, están a **30 m o menos** en línea recta y uno de los dos es de tipo PLAZA o la calle cruza en el callejero de OpenStreetMap del motor. Sin motor, no se agrupa entre calles distintas.
- **Fase 2 (con motor alojado, B1):** distancia a pie real con OSRM perfil a pie; los grupos entre calles pasan a usar los metros reales con el mismo tope.
**Criterio:** 0 grupos que atraviesen una manzana en las pruebas (revisión de los grupos propuestos en 3 jornadas).

### D2 · Depende de la posición del portal
**Validación:** correcta. Ajustes:
- **Portal de CartoCiudad primero**, como dice ADR-011.
- **Estimación por numeración:** si un portal queda en «posición aproximada» y hay dos portales de la misma acera con coordenada (por ejemplo 1 y 11), su posición se estima entre ellos por el número. Se marca «estimado» y **nunca se agrupa en silencio**: en la tarjeta sale «A pie: 1 · 3 · 7 (estimado)» y el grupo pide un toque para aceptarlo.
- **Aprendizaje del portal al entregar:** al tocar «Entregado», si el GPS tiene precisión de 15 m o mejor y está a menos de 80 m de la posición calculada, se guarda **solo el punto del portal** (CP, calle, número y coordenada redondeada a 5 m). Ni hora, ni recorrido, ni repartidor, ni paquete. Se guarda solo en el móvil y se usa la media de las veces entregadas.
**Revisión RGPD del aprendizaje:** el punto procede de la ubicación del repartidor en el momento de la entrega, así que es un tratamiento nuevo de un dato de ubicación. Base jurídica: interés legítimo del repartidor en mejorar su propia ruta (art. 6.1.f), con prueba de ponderación favorable porque solo se guarda el punto del edificio, sin hora ni traza. Minimización: coordenada redondeada y sin vínculo con la entrega. Conservación: 12 meses desde la última entrega en ese portal, y se borra con la cuenta. Información: debe figurar en la política de privacidad, que Danny aplazó; **no se puede publicar en la tienda hasta que esté**, aunque sí probar en el móvil de Danny. Se puede desactivar en Ajustes. No procede EIPD: un solo usuario, sin perfiles ni seguimiento.
**Criterio:** portales con posición exacta o aprendida en una calle ya repartida dos veces: ≥ 90 %.

### D3 · Umbrales fijos
**Validación:** correcta, con un ajuste: el callejero del móvil no dice si una vía tiene mediana o varios carriles, pero sí su tipo.
- **Umbral por tipo de vía** (del callejero): CALLE, TRAVESÍA, PLAZA, PASAJE: mismo lado 60 m, cruzando 25 m. AVENIDA, PASEO, RONDA, CARRETERA, VIAL, POLÍGONO: mismo lado 60 m y **nunca cruzando**. Sin tipo conocido: nunca cruzando.
- **Aprender de «Separar»:** si el repartidor separa un grupo en la misma calle 3 veces en 30 días, RiderBiz deja de proponerlo en esa calle y lo dice una vez: «En Calle Ulzama ya no propongo portales a pie. Puedes volver a activarlo en Ajustes». Solo se guarda la calle y el contador, en el móvil.
- Los umbrales se revisan con la medición de RB-RUTA-042 §4 a las 2 semanas.
**Criterio:** grupos separados por el repartidor ≤ 10 % tras la primera semana.

### Reglas que se mantienen
- Nunca se recomienda parar en doble fila: el texto es «Aparca cerca del 3».
- RiderBiz recomienda y el repartidor decide: la línea en la pregunta de optimizar, «Separar» con un toque, y los grupos estimados piden un toque para aceptarse.
- Nunca se dice la calle ni el nombre por voz.

### Orden propuesto (un cambio por instalación)
1. Portales a pie en la misma calle, con umbral por tipo de vía y «Separar» (sin aprendizaje).
2. Estimación por numeración, marcada «estimado».
3. Aprender de «Separar».
4. Aprendizaje del punto del portal (solo pruebas en el móvil de Danny hasta que exista la política de privacidad).
5. Distancia a pie real entre calles (cuando haya motor alojado, B1).

### Decisiones para Danny
1. ¿Apruebas las tres soluciones ajustadas y el orden de instalación?
2. ¿Aceptas que el aprendizaje del portal (paso 4) quede solo para pruebas hasta tener la política de privacidad?
3. ¿Te valen los tipos de vía en los que nunca se cruza?

## 9. v3 · Regla de Danny: portales vecinos por numeración (03/12/2026)
Danny sustituye el criterio de metros por una regla de vecindad, que se medirá en las pruebas reales: solo se agrupan **2 o 3 portales** que estén **juntos, intercalados o uno frente al otro**. Sus ejemplos válidos: 2-4, 3-6, 4-5, 2-4-1 y 3-5-7.

### Interpretación (a confirmar por Danny)
- **Juntos:** misma acera (misma paridad) y números seguidos, sin otro portal entre ellos: diferencia de 2 (2-4, 3-5, 5-7).
- **Frente o intercalados:** aceras opuestas (paridad distinta) y diferencia de 3 o menos (4-5, 2-1, 3-6, 6-3). Con diferencia de 5 o más ya no (por ejemplo 3-8).
- **Grupo de 3:** cada portal debe ser vecino de al menos otro del grupo y, en la misma acera, el primero y el último no pueden estar a más de 4 números (3-5-7 sí; 3-5-9 no). Ejemplos: 2-4-1 sí (2 y 4 juntos, 1 frente al 2); 3-5-7 sí.
- **No se agrupan:** 1 y 11 del primer ejemplo (diferencia de 10), más de 3 portales, ni portales de calles distintas.

### Lo que cambia respecto a la v2
- La vecindad sale del **número de portal leído en la etiqueta**, que ya existe en cada paquete. Así el grupo no depende de la posición del portal en el mapa, y desaparece la mayor parte de la deficiencia 2.
- La distancia queda solo como **control de seguridad**: si los dos portales tienen coordenada exacta y están a más de 60 m (numeraciones raras, portales grandes), no se agrupa.
- Tipos de vía: en avenidas, paseos, rondas, carreteras, viales y polígonos solo se agrupan portales de la misma acera, nunca de enfrente.
- La estimación por numeración y la distancia a pie entre calles dejan de ser necesarias para esta regla. El aprendizaje del punto del portal queda como mejora opcional del control de seguridad.

### Criterios medibles en las pruebas reales
- Grupos propuestos que el repartidor separa: ≤ 10 % en la primera semana.
- Paradas de la furgoneta ahorradas por jornada (se registra en `REAL_FLOW stage=walk_group`).
- Segundos por portal agrupado frente a portal suelto, en la misma calle: objetivo −15 %.

### Orden propuesto (un cambio por instalación)
1. Regla de vecindad de Danny, con control de 60 m, tipo de vía y «Separar».
2. Aprender de «Separar» (3 veces en 30 días en una calle → deja de proponerlo allí).
3. Opcional y solo para pruebas hasta tener la política de privacidad: aprender el punto del portal.

### Decisiones para Danny
1. ¿Es correcta la interpretación de «juntos» y «frente o intercalados»? En especial: ¿3-6 vale y 3-8 no?
2. ¿Apruebas el orden de instalación?
3. ¿Dejamos el paso 3 solo para pruebas hasta tener la política de privacidad, o lo quitamos?
4. ¿Te valen los tipos de vía en los que nunca se agrupan portales de enfrente?

## 10. v4 · «Enfrente» se decide con el mapa (Danny, 03/12/2026)
Matiz de Danny: en algunas calles el portal 2 está frente al 9, así que la diferencia de números no sirve para saber qué está enfrente.

### Regla revisada
- **Juntos (misma acera):** por numeración, como en la v3: misma paridad y números seguidos (2-4, 3-5-7). Si los dos portales tienen posición exacta, además deben estar a 60 m o menos (control de seguridad).
- **Enfrente o intercalados (aceras opuestas):** **por el mapa, nunca por la numeración**. Dos portales de paridad distinta están enfrente si los dos tienen posición exacta de portal (CartoCiudad o aprendida) y están a **30 m o menos** en línea recta: el ancho de una calle con aceras más el desfase entre portales. Así 2 y 9 se agrupan si de verdad están enfrente, y 3 y 6 no, si no lo están.
- **Grupos de 3:** cada portal vecino de otro, con la regla que corresponda a cada par.
- **Vías anchas:** en avenidas, paseos, rondas, carreteras, viales y polígonos nunca se agrupan portales de enfrente.

### Qué pasa sin posición exacta del portal
- **Misma acera:** se agrupa por numeración, porque los números seguidos de una acera están juntos. La tarjeta lo dice: «A pie: 3 · 5 (por numeración)».
- **Enfrente:** **no se agrupa nunca**. RiderBiz no puede saber qué hay al otro lado sin la posición del portal, y no adivina.
- **Cómo se reduce este caso:** el aprendizaje del punto del portal al entregar (paso 3). Tras una entrega en un portal, su posición pasa a ser exacta y la próxima vez ya se puede agrupar enfrente. Por eso pasa de opcional a **recomendado**, solo en pruebas hasta que exista la política de privacidad.

### Orden propuesto (un cambio por instalación)
1. Misma acera por numeración y enfrente por mapa (30 m), con el control de 60 m, el tipo de vía y «Separar».
2. Aprender de «Separar».
3. Aprender el punto del portal al entregar (solo pruebas hasta tener la política de privacidad).

### Decisiones para Danny
1. ¿Apruebas «enfrente» por el mapa con 30 m, y que sin posición exacta solo se agrupen portales de la misma acera?
2. ¿Apruebas el orden, con el paso 3 solo para pruebas hasta tener la política de privacidad?
3. ¿Te valen los tipos de vía en los que nunca se agrupan portales de enfrente?

## 11. v5 · Conjuntos de pisos con portales en patios interiores (Danny, 03/12/2026)
Ejemplo de Danny: los bloques de las calles José María Jimeno Jurío, Blas de la Serna y Antonio Conejo (La Milagrosa, Pamplona). Los portales están en patios interiores, no dan a la calle de su dirección y pueden ser de calles distintas, pero se reparten a pie desde un mismo sitio. Ni la numeración ni la acera sirven aquí.

### Cómo detectarlos sin adivinar (fuentes oficiales)
- **Manzana catastral:** el catastro divide la ciudad en manzanas (bloques rodeados de calles). Los portales de un conjunto con patio interior están en la misma manzana, aunque su dirección sea de calles distintas. En Navarra el catastro es del Gobierno de Navarra (IDENA), con licencia **CC BY 4.0**: parcelario y manzanas por descarga (catastro.navarra.es/descargas) y servicio INSPIRE de parcelas (inspire.navarra.es/services/CP/wfs). También publica las direcciones INSPIRE (inspire.navarra.es/services/AD/wfs), que pueden situar el portal mejor que CartoCiudad. Fuera de Navarra y País Vasco, el mismo dato lo da la Dirección General del Catastro (INSPIRE), con su licencia de reutilización con atribución.
- **Regla:** dos o tres portales se agrupan como «mismo conjunto» si los dos tienen posición exacta de portal, están en la **misma manzana catastral** y a **80 m o menos** entre sí. Si falta la posición exacta o la manzana, no se agrupan. Se respeta la regla de no adivinar.
- **Datos en el móvil, sin enviar direcciones:** las manzanas se preparan una vez para los CP de las zonas del repartidor, como el callejero que ya lleva la app. Así no se manda ninguna dirección de entrega a un servicio externo (minimización).

### Paso previo obligatorio: comprobar los datos (sin código en la app)
Antes de programar hay que verificar con los datos oficiales de esas tres calles:
1. que sus portales caen en manzanas comunes;
2. que la posición del portal (CartoCiudad o direcciones INSPIRE de Navarra) está en la puerta del patio y no en la fachada de la calle;
3. el tamaño del fichero de manzanas para las zonas de Danny.
Si alguna de las tres falla, la detección automática no es fiable y queda solo la vía manual.

### Vía manual (siempre disponible)
En la tarjeta de la parada, un toque en «Unir con la siguiente» junta dos paradas que el repartidor sabe que se reparten a pie juntas. RiderBiz lo recuerda para esos dos portales y lo propone la próxima vez, con «Separar» para deshacerlo. Se guarda solo el par de portales (CP, calle y número, sin nombres ni fechas), en el móvil, durante 12 meses desde el último uso.

### Cómo se ve y se dice
- Tarjeta: «Mismo conjunto · A pie: Blas de la Serna 3 · Antonio Conejo 2».
- Voz: «Próxima parada, á, 4. Mismo conjunto, 2 portales. Tienes 3 entregas.» No se dice la calle.

### Revisión legal
- Catastro de Navarra: CC BY 4.0 con atribución «Gobierno de Navarra». Se añade a los créditos del mapa junto a CartoCiudad y OpenStreetMap.
- RGPD: la manzana y las direcciones de portal son datos públicos de inmuebles, sin titulares. La app no consulta datos del titular ni referencias catastrales de vivienda. La vía manual guarda direcciones de entrega sin nombres; se informa en la política de privacidad pendiente y se puede borrar en Ajustes.
- Nunca se recomienda la doble fila.

### Orden propuesto (un cambio por instalación)
1. Regla de la v4: misma acera por numeración, enfrente por mapa, con «Separar».
2. «Unir con la siguiente», recordado en el móvil.
3. Aprender de «Separar».
4. Comprobación de datos de La Milagrosa y, si sale bien, «mismo conjunto» por manzana catastral.
5. Aprender el punto del portal al entregar (solo pruebas hasta tener la política de privacidad).

### Decisiones para Danny
1. ¿Apruebas detectar los conjuntos por manzana catastral (80 m, posición exacta) tras comprobar los datos de esas tres calles?
2. ¿Apruebas «Unir con la siguiente» como vía manual?
3. En un conjunto, ¿mantenemos el máximo de 3 portales o permitimos más?
4. Siguen pendientes: «enfrente» por el mapa con 30 m, el orden y los tipos de vía.

## 12. v6 · «Agrupar portales» y «Desagrupar» a mano, y RiderBiz aprende (Danny, 03/12/2026)
Sustituye a «Unir con la siguiente» y «Separar» de las versiones anteriores.

### Agrupar portales
- En la tarjeta de la parada, un **icono «Agrupar portales»** (dos flechas que se unen), de 48 dp. TalkBack lo lee como «Agrupar portales».
- Al tocarlo se abre una lista con las **paradas pendientes cercanas**: las de la misma calle o manzana y las 5 siguientes de la ruta, cada una con su ID y su portal («A-03 · Portal 5»). Nunca se muestran nombres.
- Se marcan los portales que se quieren unir y se toca «Agrupar».
- **Toques:** 3 para unir un portal (icono, portal, Agrupar) y 1 más por cada portal extra. Máximo 3 portales por grupo, salvo lo que Danny decida para los conjuntos.

### Desagrupar
- En la tarjeta de una parada agrupada, el **icono «Desagrupar»** (flechas que se separan).
- Abre la lista de portales del grupo: se marcan los que se quieren sacar y se toca «Desagrupar». También hay un botón «Desagrupar todos».
- **Toques:** 3 para sacar un portal; 2 para deshacer el grupo entero.
- Los portales que salen vuelven a ser paradas sueltas en su sitio de la ruta. La ruta no se reordena sola.

### Cómo aprende RiderBiz
- Cuando el repartidor agrupa dos portales a mano, RiderBiz guarda que **ese par se reparte junto**. La próxima vez que lleguen paquetes para esos dos portales, lo **propone** (en la línea de la pregunta de optimizar y en la tarjeta), sin aplicarlo solo.
- Si el repartidor desagrupa ese par 2 veces, deja de proponerlo.
- La regla automática (misma acera por numeración, enfrente por mapa, mismo conjunto por manzana) y lo aprendido se suman. Lo aprendido del repartidor tiene prioridad: un par que él desagrupó no se vuelve a proponer, aunque la regla lo permita.

### Qué se guarda al aprender (sin datos personales)
- Solo una **huella** de cada par de portales: un código cifrado (SHA-256 con una clave propia del móvil) calculado a partir del CP, la calle y el número. Con la huella se reconoce el par, pero no se puede saber qué dirección es.
- Junto a la huella: cuántas veces se agrupó y se desagrupó, y el **mes** del último uso (para borrarlo).
- Nada más: ni nombres, ni fechas exactas, ni paquetes, ni la posición del repartidor.
- Se guarda solo en el móvil, se borra a los 12 meses sin usarse, desde Ajustes («Olvidar portales agrupados») o al borrar la cuenta. Se informará en la política de privacidad pendiente.

### Criterios medibles
- Agrupar un portal a mano: ≤ 3 toques. Sacar un portal: ≤ 3 toques.
- Pares aprendidos que se vuelven a proponer y el repartidor acepta: ≥ 80 % en la segunda semana.
- Diagnóstico `REAL_FLOW stage=walk_group source=rule|learned|manual size=N`, sin direcciones.

### Orden propuesto (un cambio por instalación)
1. «Agrupar portales» y «Desagrupar» a mano en las tarjetas (sin aprendizaje).
2. Aprender de lo que agrupa y desagrupa el repartidor (huellas en el móvil).
3. Regla automática: misma acera por numeración y enfrente por mapa (30 m), con tipos de vía.
4. Comprobación de datos de La Milagrosa y «mismo conjunto» por manzana catastral, si los datos lo permiten.
5. Aprender el punto del portal al entregar (solo pruebas hasta tener la política de privacidad).

Se empieza por lo manual porque da valor desde el primer día, no depende de ningún dato externo y alimenta el aprendizaje.

### Decisiones para Danny
1. ¿Apruebas «Agrupar portales» y «Desagrupar» tal como están descritos (toques y lista de paradas cercanas)?
2. ¿Apruebas que aprenda con huellas cifradas y que deje de proponer un par desagrupado 2 veces?
3. ¿Apruebas el nuevo orden, empezando por lo manual?
4. Siguen pendientes: máximo de portales en un conjunto, «enfrente» por el mapa con 30 m, manzana catastral tras comprobar datos y vías anchas.

## 13. v7 · Orden final (Danny, 03/12/2026)
Danny aclara que lo principal es la regla automática ya aprobada, la que sustituye a los grupos de la referencia. «Agrupar portales» y «Desagrupar» son **opcionales**: el repartidor no tiene que tocarlos nunca para que la función trabaje.

Orden (un cambio por instalación):
1. **Regla automática:** misma acera por numeración (2-4, 3-5-7) con control de 60 m; enfrente solo por el mapa (posición exacta y 30 m o menos); nunca enfrente en avenidas, paseos, rondas, carreteras, viales y polígonos; máximo 3 portales. Se propone en la pregunta de optimizar («N portales a pie · Revisar»), se muestra en la tarjeta («Aparca cerca del 3 · A pie: 1 · 3 · 5») y lo dice el anuncio al arrancar. «Desagrupar» opcional en la tarjeta.
2. «Agrupar portales» opcional en la tarjeta.
3. Aprendizaje de lo que el repartidor agrupa y desagrupa (huellas cifradas en el móvil).
4. «Mismo conjunto» por manzana catastral, tras comprobar los datos de La Milagrosa.
5. Aprender el punto del portal al entregar (solo pruebas hasta tener la política de privacidad).

Valores de partida, que se ajustarán con la medición: 60 m en la misma acera, 30 m enfrente, máximo 3 portales (también en conjuntos) y la lista de vías anchas de arriba.

## 14. Paso 1 implementado e instalado (03/12/2026)
- `walk_groups.dart`: regla de vecindad (misma acera por numeración con control de 60 m; enfrente solo con posición exacta y 30 m en vías estrechas; nunca enfrente en vías anchas; máximo 3; el portal donde aparcar es el de menos metros a pie o el del medio). Los polígonos quedan fuera del paso 1 (Danny, 03/12/2026) y tendrán su propia regla en un cambio posterior: naves seguidas de la misma calle por distancia en el mapa (puertas a 40 m o menos, no por número), nunca enfrente, misma nave o parcela con varias empresas como una sola parada, horario de cierre como observación al leer y dicho en el anuncio, y agrupado manual.
- Pregunta de optimizar: «N portales a pie en M paradas». Tarjeta «Siguiente paquete»: «Aparca cerca del 3 · A pie: 1 · 3 · 5» (con «(por numeración)» si no hay posición exacta) y botón opcional «Desagrupar» (uno, varios o todos; se guarda solo para la jornada). Los portales del grupo van seguidos en la ruta; el resto del orden no cambia. Anuncio al arrancar: «Aparca cerca del 3. A pie: 1, 3 y 5.»
- Diagnóstico: `REAL_FLOW stage=walk_group groups=N portals=N numbering=N` y `stage=walk_ungroup`.
- Tests: `walk_groups_test.dart`, `next_stop_announcement_test.dart` y el flujo en `parcel_workflow_widget_test.dart`. Suite 1396 y batería RB-QA-001 superadas.
