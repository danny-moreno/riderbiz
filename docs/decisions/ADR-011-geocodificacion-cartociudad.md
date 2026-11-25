# ADR-011 · Geocodificación con CartoCiudad como segunda fuente

Estado: ACEPTADO · 21 de noviembre de 2026 · Aprobado por Danny.

## Problema y evidencia
El geocodificador del móvil (Android Geocoder) no siempre conoce el portal ni, a veces, la calle. En la prueba del 21/11/2026 una dirección correcta quedó «no encontrada» y otras solo tenían posición de calle (RB-DIR-001). Las paradas sin portal bloquean o degradan la optimización de ruta (DEC-2026-003).

## Decisión
1. Orden de consulta: (1) geocodificador del móvil con portal exacto; (2) CartoCiudad (IGN) con portal exacto; (3) posición de calle de cualquiera de las dos, marcada «posición aproximada»; (4) ventana «Corrige dirección».
2. CartoCiudad solo se consulta si el móvil no da el portal exacto, con un máximo de 3 s. Sin red se omite y la parada queda pendiente sin bloquear.
3. Envío mínimo: solo nombre de calle, número de portal y código postal (`q`, `cod_postal_filter`), por HTTPS a `www.cartociudad.es/geocoder/api/geocoder/candidates`. Nunca nombre del destinatario, piso, puerta, teléfono ni identificadores del envío.
4. Los diagnósticos solo registran recuentos (`REAL_GEOCODE ... source=cartociudad`), nunca la dirección.
5. La parada guarda `coordinateSource: cartociudad_address_lookup`.
6. Navegación externa: cuando se añada, se pasarán siempre coordenadas, nunca texto.

## Alternativas
- Catastro (OVC): orientado a referencia catastral, no a geocodificar repartos en tiempo real. CartoCiudad ya integra sus portales.
- Servicios comerciales: coste y transferencia de datos a terceros; descartados para V1.

## Licencia
Datos y servicio CartoCiudad bajo CC BY 4.0. Atribución visible junto a la del mapa: «© OpenStreetMap contributors · ODbL · Direcciones: CartoCiudad © IGN». Al crear la pantalla de información legal se repetirá allí.

## Registro de actividades (ROPA) · entrada propuesta
- Tratamiento: localización de paradas de reparto.
- Finalidad: obtener coordenadas para planificar la ruta.
- Datos: dirección postal del punto de entrega (calle, portal, CP). Sin datos identificativos.
- Destinatario: Instituto Geográfico Nacional (Administración General del Estado, España). Sin transferencia internacional.
- Base: ejecución de la actividad de reparto del responsable (repartidor/flota).
- Conservación: la respuesta de CartoCiudad no se guarda en caché; solo las coordenadas en la parada, que se purgan con la jornada (ADR-003). La memoria local de correcciones de «Corrige dirección» expira al cambiar de día.

## Evaluación previa de EIPD (DPIA)
- No hay tratamiento a gran escala de categorías especiales, ni perfilado, ni decisiones automatizadas con efectos jurídicos.
- Una dirección sin nombre reduce la identificabilidad, aunque puede ser dato personal combinada con otros datos.
- Conclusión provisional: no se requiere EIPD completa por esta funcionalidad aislada; revisar si se amplía a otros países o proveedores. Pendiente de validación del responsable.

## Revisión RGPD / LOPDGDD (21/11/2026)
- Base jurídica: interés legítimo en planificar la entrega encargada (art. 6.1.f RGPD), con el envío limitado a la dirección de entrega. Cumple para este flujo, condicionado a la definición general de roles (pendiente 2).
- Minimización (art. 5.1.c): solo calle, portal y CP; sin nombre, piso, puerta ni identificadores. Cumple.
- Transferencias internacionales: el destinatario es el IGN, organismo público español; servicio alojado en España. Sin transferencias fuera de la UE. Cumple.
- Conservación (art. 5.1.e): sin caché de respuestas; coordenadas y correcciones limitadas a la jornada. Cumple.
- Seguridad (art. 32): HTTPS, sin registros con direcciones. Cumple.
- Deber de información (arts. 13-14): NO CUMPLE todavía. La app no tiene política de privacidad ni pantalla de información legal donde citar al IGN como destinatario. Pendiente 1.

Pendientes generales (no exclusivos de este ADR):
1. Crear la política de privacidad y la pantalla de información legal, incluyendo al IGN como destinatario y la atribución de CartoCiudad.
2. Definir los roles: operador como responsable de los datos del destinatario, repartidor/flota como encargado y RiderBiz como subencargado o proveedor (art. 28), con su contrato de encargo. ADR-003 lo deja abierto.

## Validación del responsable
Danny valida el 21 de noviembre de 2026 la evaluación previa (no se requiere EIPD completa para este flujo) y exige que RiderBiz cumpla toda la normativa europea de privacidad. La validación queda condicionada a cerrar los pendientes 1 y 2 antes del lanzamiento.

## Pruebas
`test/features/workspace/cartociudad_geocoder_test.dart`: consulta mínima, filas bilingües, orden de fuentes, sin llamada externa si el móvil acierta, sin red sin bloqueo.
