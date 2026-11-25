# RB-OCR-023 · Modelos de etiqueta y lectura por zonas

Fecha: 2026-10-31. Estado: primera versión de prueba; validación física pendiente.

## Decisión

El usuario enseña varios diseños por operador o marca. RiderBiz compara una huella visual del diseño fijo, localiza la etiqueta en la imagen actual y dirige el OCR al bloque que contiene los tres campos señalados. No es un modelo neuronal entrenado ni un catálogo precargado de todas las etiquetas europeas.

La prueba conserva el lector general, las mejoras para texto pequeño, el control automático de luz, el detector de logotipos, la referencia postal guardada y RB-OCR-022 (localidad y provincia unidas por el OCR). No registra paquetes reales ni modifica tarifas o recorridos aceptados.

## Uso en el Samsung

1. Ejecutar el instalador con `--run`. Antes de abrir la cámara exige formato, análisis Flutter y la suite Flutter completa.
2. Enfocar una etiqueta completa, frontal, nítida y sobre un fondo que contraste. Dejar un margen alrededor del papel.
3. Pulsar **Enseñar etiqueta** y después **Enseñar con esta captura**. También hay acceso desde la revisión de lectura.
4. Elegir la marca/operador y un nombre que distinga ese diseño, por ejemplo «DHL Parcel Connect vertical».
5. Arrastrar primero sobre el borde completo de la etiqueta. Después, marcar destinatario, calle/número y CP/localidad. El selector avanza por esos tres campos; permite volver a elegirlos para corregirlos.
6. Seleccionar **Excluir zona variable** para cubrir códigos de barras, referencias, remitente u otros bloques que cambian entre paquetes. Se admiten hasta ocho exclusiones. Si se vuelve a dibujar el borde, se reinician todas las zonas.
7. La lupa permite ampliar o desplazar la imagen. Volver al lápiz para dibujar.
8. Guardar. La pantalla espera a la escritura y conserva el trabajo si falla. Volver al lector y repetir la prueba con OTRO paquete del mismo diseño.

No guardar como modelos distintos dos copias indistinguibles del mismo diseño: ante un empate el sistema vuelve al lector general. Es preferible enseñar una variante por diseño real y probarla con varios paquetes cuyos datos sean diferentes.

## Datos conservados

Preferencias locales versionadas: `riderbiz.ocr.learned_label_models.v1`, máximo 16 modelos. Cada uno guarda nombre, identificador de una de las 12 marcas conocidas por este prototipo, proporción, rectángulos normalizados y una huella de 16 × 24 celdas (384 bytes). Un mismo operador puede tener varios modelos.

No se guarda la foto ni una copia de los valores leídos como parte del modelo. La foto en gris permanece temporalmente en memoria para dibujar y se libera al reemplazarla o cerrar el lector; la copia usada al enseñar se libera al abandonar ese flujo. El bloque que une los tres campos de entrega, ampliado con margen, y las exclusiones se ponen a cero en la huella. El resto de la huella representa tinta de baja resolución: marcar también las demás zonas variables. No escribir datos personales en el nombre del modelo.

El almacén valida versión, regiones, marcas, duplicados y límites. Una escritura fallida mantiene el catálogo anterior; un catálogo ilegible no se borra silenciosamente y ofrece reintento. Los modelos permanecen entre cierres normales; desinstalar o borrar datos de la aplicación puede eliminarlos. No hay sincronización entre teléfonos en esta versión. La base SQLite principal conserva su esquema y contenido.

## Selección y lectura

La búsqueda identifica hasta tres componentes de papel claro con contraste, comprueba proporción (tolerancia 12 %) y compara tinta estática en segundo plano. Umbral experimental 0,90 y margen 0,08 frente al siguiente candidato. La puntuación no es una probabilidad ni está calibrada con una colección real.

Exige el mismo modelo y posición estable en dos observaciones con reloj distinto, dentro de dos segundos. Los rectángulos se trasladan al borde encontrado en cada nueva imagen; no se reutilizan las coordenadas de pantalla del ejemplo.

Se recorta la unión del destinatario, la calle y el destino sobre el NV21 original, conservando rotación y pares de crominancia. No se amplía artificialmente ni se hacen tres llamadas OCR para esos tres campos. El resultado mantiene el analizador y la confirmación de dirección en dos imágenes frescas; todavía no hay un analizador independiente por cada rectángulo.

Tras tres observaciones guiadas se intercala la política general de lectura. Diseño desconocido, empate, borde cortado o proporción incompatible vuelven al lector general. Si el recorte no obtiene dirección válida, falla o contradice las señales del operador, se reinicia el seguimiento y la siguiente imagen vuelve al modo general.

La fuente de operador se muestra como **diseño enseñado** o combinada con otras señales. No se hace pasar una plantilla por un logotipo detectado. La marca Amazon sigue separada del transportista de última milla.

## Límites y validación

Esta versión necesita papel claro completo, aproximadamente frontal y separado del fondo. No corrige perspectiva, curvatura o arrugas mediante transformación geométrica. Inclinación fuerte, papel blanco sobre blanco, daños o diseños con casi todo el contenido variable pueden impedir el reconocimiento. El OCR general sigue disponible. No se promete una reducción de milisegundos sin medición física.

Verificado aquí: análisis estático de todas las fuentes y tests con los paquetes fijados y las fuentes oficiales de Flutter; 473 pruebas Dart/SQLite aprobadas y 28 omitidas que ya estaban omitidas en el banco anterior. Las 24 nuevas cubren localización, escala, variación de campos y códigos excluidos, empates, almacenamiento, rotaciones NV21, aislamiento y conflictos entre diseño/logotipo.

Se añaden tres pruebas de widgets para guardado pendiente, error con reintento y borrado fallido. No se ejecutó el motor Flutter, ML Kit nativo ni la cámara física en este entorno. El instalador exige `fvm flutter analyze` y `fvm flutter test` en el Mac antes de lanzar la prueba.

Prueba física necesaria: enseñar una Amazon y una DHL, repetir con otros paquetes del mismo diseño, alternar operador, mover la etiqueta, variar luz e inclinación, tapar el logo y comprobar que un diseño desconocido no hereda la marca anterior. Comparar exactitud y tiempo con `--run-base`; esta comparación también desactiva texto pequeño y alta resolución, por lo que no aísla por sí sola el coste de las plantillas. Para aislarlo, repetir las mismas opciones de cámara cambiando únicamente `OCR_LABEL_MODELS`.

Los registros de formato, análisis, tests y cámara se añaden en **Escritorio/registros/riderbiz_modelos_etiquetas_1080.txt**. El modo `--check` no abre la cámara. El modo `--run-base` conserva el control 720 y desactiva plantillas; `--organize-logs` mantiene la organización de registros previa. El instalador hace copia de fuentes, comprueba versiones y ofrece restauración. Restaurar fuentes no elimina las preferencias ya guardadas del teléfono.

## Referencia DHL revisada

Fuente consultada 2026-10-31: [guía de etiquetas de DHL eCommerce](https://api-gw.dhlparcel.nl/docs/guide/chapters/04-labels.html), secciones de destinatario/remitente, devoluciones, bultos y consulta de etiquetas. La guía distingue `labelType`, `trackerCode` y `routingCode`; permite recuperar etiquetas propias con autorización. No publica coordenadas de lectura ni un catálogo exhaustivo de diseños. [Autenticación](https://api-gw.dhlparcel.nl/docs/guide/chapters/01-authentication-and-authorization.html).

Aplicación a RiderBiz: conservar variantes de diseño; enseñar el bloque de destinatario; excluir remitente y códigos variables de la comparación; tratar devoluciones como diseños separados; no derivar el transportista de última milla exclusivamente del diseño. No se integran llamadas DHL ni se precargan coordenadas deducidas sin una muestra verificada. Una futura integración debe contrastarse con la [especificación generada de DHL](https://api-gw.dhlparcel.nl/docs/), que la propia introducción señala como referencia técnica principal.


### Referencia principal corregida: Parcel Connect / eConnect

El usuario precisa que su última milla usa la familia [Parcel Connect, publicada como eConnect (DHL eCommerce Europe)](https://developer.dhl.com/parcel-connect). Esta será la referencia principal para sus modelos DHL; la guía neerlandesa anterior queda como referencia complementaria y sus campos no se trasplantan a eConnect sin comprobarlos.

La página publica ejemplos separados de entrega y devolución, tamaños 15 × 10 y 21 × 10 cm, e identificadores ASC MH10, GS1 o S10. No asumir que los códigos contienen toda la dirección ni que la marca confirma por sí sola la empresa de última milla.

Decisión de implementación: nombrar los modelos por producto, variante y tamaño observado; marcar el destinatario de entrega y excluir códigos y remitente de la huella. Enseñar una muestra distinta para una devolución o una variante de punto de recogida. Los nombres/tamaños de la documentación no precargan una huella válida: hay que enseñar y verificar el diseño físico. La actualización no genera envíos, no consulta tracking y no solicita credenciales DHL.
