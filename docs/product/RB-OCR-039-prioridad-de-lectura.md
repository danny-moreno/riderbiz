# RB-OCR-039 · Prioridad de lectura de etiquetas

Norma establecida por Danny el 21 de noviembre de 2026. Rige para todo cambio del lector, de la confirmación y del guardado de paquetes.

## Orden de prioridad

1. **Dirección.** Calle, número, piso y puerta. Los dígitos nunca se corrigen ni se aproximan.
2. **Código postal y localidad.** Con la dirección forman el dato de ruta.
3. **Operador.** Con este dato se realiza la contabilidad (operador de facturación confirmado y copia de la tarifa). Sin operador verificado no se guarda: la captura queda pendiente de resolver.
4. **Destinatario.** Es el último dato y es opcional para guardar.

Los datos de optimización de ruta (dirección y código postal) y el operador son obligatorios para registrar un paquete. El nombre del destinatario no.

## Reglas derivadas

- Un nombre ilegible o con errores de OCR no detiene la lectura ni el guardado. Si se lee, se conserva; si no, el paquete se registra con destinatario vacío.
- La confirmación entre lecturas independientes se basa en dirección, código postal y localidad, no en el nombre.
- La identidad de un paquete se forma con calle, código postal, localidad y, en Amazon, las cuatro cifras. Nunca con el nombre.
- En Amazon, las cuatro cifras bajo el código bidimensional superior izquierdo solo diferencian paquetes para un mismo destinatario o dirección. Un destinatario puede tener varios paquetes del mismo operador.
- El operador se identifica por la etiqueta. La selección del repartidor por sí sola no lo acredita. El destinatario no identifica al operador y el contexto del operador no suministra la dirección.
- La contabilidad depende del identificador normalizado del operador y de la copia de la tarifa, no de los datos personales del destinatario (RB-SPIKE-015).

## Objetivo de tiempo

Leer y guardar una etiqueta real con impresión tenue en 2 a 5 segundos como máximo, manteniendo la cámara sobre ella.

Actualización del 22/11/2026, criterio de Danny en el hilo del proyecto (mensaje cmsg_01NWyCGge5rcZj482Kj2hqETAiCLG67BgGktYiTspdaewC): el tiempo de cada etiqueta se reduce al mínimo. El objetivo es 2 s y el máximo, 4 s. Dentro de ese tiempo la lectura debe ser correcta (dirección, CP, localidad y operador), sin fallos. Medición por etiqueta en el dispositivo, desde el primer fotograma con texto hasta el guardado (`REAL_OCR_PROBE`, `REAL_OCR_SAVED` y `REAL_MAP_CHECK`). Una etiqueta que no se resuelve en ese tiempo abre el aviso de corrección al momento (RB-DIR-001).

## Notas de implementación (21 de noviembre de 2026)

- `RealLabelProbeDraft.addressKeyFor(includeRecipient:)` permite excluir el nombre de la clave de confirmación; el lector la excluye en lecturas Amazon con plantilla.
- `amazonDestinationPiece` compone la identidad con calle, código postal, localidad y cifras.
- `CaptureAssignmentStore.assign` ya no rechaza un paquete por falta de destinatario.
- Los paquetes guardados antes de este cambio usan una clave de pieza con nombre. Conviene empezar las pruebas con una jornada vacía.

## Pendiente de validar

Medición en dispositivo con las etiquetas 8212 y 9957 para el mismo destinatario, con el objetivo de tiempo anterior.

## Cambio del 23/11/2026: el nombre del destinatario ya no se guarda (DEC-2026-008)
El nombre deja de formar parte de la lectura que se guarda. La prioridad queda así: 1) dirección; 2) código postal y localidad; 3) operador. Los paquetes del mismo destino se distinguen por el portal, el número GLS, las 4 cifras de Amazon o «Otro paquete».

