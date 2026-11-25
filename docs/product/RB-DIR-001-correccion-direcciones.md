# RB-DIR-001 · Corrección de direcciones (anexo técnico de DEC-2026-004)

Fecha: 21 de noviembre de 2026 · Aprobado por Danny.

## Reglas aplicadas en la app

1. **Patrón de dirección.** Calle, portal y piso/puerta, separados por comas, espacios o «·». El portal es el primer número sin ordinal que solo va seguido de piso o puerta. Los números nunca se corrigen por parecido (`lib/features/postal/address_pattern.dart`).
2. **Etiqueta sin calle válida.** Si la calle no tiene portal o es solo la localidad, la lectura no se guarda sola y se abre «Corrige dirección» con lo impreso. Primero se propone una corrección fiable con «Confirmar» (una corrección ya confirmada para esa etiqueta y CP, guardada solo en el móvil, o una dirección del mapa con portal en ese CP). Si no hay propuesta, se abre el campo con autocompletado de calles del CP tras escribir 2 letras. Para todos los operadores.
3. **Búsqueda en el mapa desde el CP leído.** Se compara la calle sin artículos, abreviaturas ni tipo de vía cuando uno de los dos lo omite (Calle y Plaza siguen siendo distintas), y la localidad con cualquiera de sus nombres oficiales para ese CP. Un resultado sin CP vale si coincide la localidad.
4. **Corrección automática** solo con un candidato sin duda (mismo CP, localidad y portal, como mucho 2 letras de diferencia y en el callejero oficial si el CP está cubierto). Visible en una línea de la pregunta de optimizar, trazable y reversible.
5. **Posición aproximada.** Si el mapa conoce la calle pero no el portal, se usa la posición de la calle solo cuando no existe posición de portal. La parada queda marcada «posición aproximada» en Preparación y en la parada durante el reparto, sin ventanas extra (`coordinateSource: street_level_address_lookup`).
6. **GLS.** El bloque del destinatario no trae CP; se toma el único CP suelto de la etiqueta (junto al código de ruta) y se une a la localidad leída. La línea del logo («GLS.» o «GLS.» + seguimiento) identifica el operador aunque esté dentro del recuadro. Excepción acotada a RB-OCR-034.

## Corrección durante la lectura (criterio de tiempos, 22/11/2026)
Criterio fijado por Danny en el hilo del proyecto (mensaje cmsg_01NWyCGge5rcZj482Kj2hqET79oH4RY5Etgy6RG1iHZkL7): RiderBiz resuelve la lectura por sí sola en 2 a 4 s. Solo si no puede, el aviso de corrección con sus coincidencias salta en ese momento, con la etiqueta en la mano, sin dejarlo para «Finalizar lectura».
- En cuanto la dirección está confirmada, se comprueba en el mapa (dispositivo y CartoCiudad), en segundo plano. La lectura espera como máximo 3 s esa respuesta.
- Si el mapa conoce la calle con su portal, se guarda.
- Si no la conoce y hay un único candidato sin duda, se guarda y RiderBiz la corrige al finalizar, marcada y con opción de deshacer.
- Si no la conoce y no hay un candidato único, se abre «Corrige dirección» con las coincidencias dentro del CP leído.
- Si el mapa no responde en 3 s (sin red), no bloquea: se guarda y la comprobación se repite al finalizar.
- Las propuestas salen solo de la etiqueta leída, nunca de lecturas anteriores. Una etiqueta sin nombre de calle (solo la localidad) abre «Corrige dirección» vacío.
- Criterios de aceptación: lectura de etiqueta legible con objetivo 2 s y máximo 4 s, sin fallos (RB-OCR-039), medida como `first_matching_frame_to_save` y por etapas con `REAL_MAP_CHECK` (found, candidates, ms). Aviso de corrección como máximo 4 s después de confirmar la dirección. Tests: `street_review_rule_test.dart` y `stop_candidates_cartociudad_test.dart`.

## Diagnóstico (solo metadatos)

`REAL_FLOW`, `REAL_GEOCODE`, `REAL_GLS_POSTCODE`, `REAL_FIELD_VOTE`, `REAL_AMAZON_MATRIX`.

## Cambio en RB-OCR-039: CP deducido (21/11/2026, aprobado por Danny)

Solo cuando la etiqueta no permite obtener el código postal (bloque del destinatario de GLS, con el CP fuera del recuadro; etiquetas de almacén como Logisfashion, que no lo imprimen). Si el CP se lee, se usa el leído.

- Con calle y portal válidos y la localidad o provincia impresas, RiderBiz consulta en segundo plano CartoCiudad (solo calle y portal, filtrado por provincia) sin detener la cámara.
- Con un único CP coincidente (mismo portal, localidad o provincia), se completa la lectura y queda marcada `CP_DEDUCIDO`; la confirmación muestra «CP deducido de la dirección».
- Con varios CP o ninguno, no se deduce: se pide con «Completar datos».
- Calle con portal y operador siguen siendo obligatorios para guardar. El CP deducido sigue validándose contra el catálogo postal y la zona.

Nota de implementación: el guardado exige zona por CP, por eso la deducción se hace durante la lectura (en segundo plano) y no al finalizar.
