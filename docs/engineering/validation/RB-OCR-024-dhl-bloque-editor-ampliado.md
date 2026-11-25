# RB-OCR-024 · Bloque DHL preconfigurado y editor ampliado

Fecha: 2026-10-31. Primera versión de prueba. Cámara física y motor Flutter pendientes de ejecución en el Mac.

## Petición y decisión

El usuario encuentra demasiado pequeño el editor en el teléfono y aporta un ejemplo DHL Parcel Connect. Explica que el bloque delimitado por cuatro esquinas contiene destinatario, dirección, código postal, localidad y país, y solicita que preparemos el modelo directamente.

Se incluye de serie una guía geométrica para ese bloque DHL. No hay que marcar manualmente sus tres campos ni guardar una plantilla desde el Samsung. La guía busca las cuatro marcas en la imagen actual: no usa coordenadas absolutas de la foto de ejemplo ni copia sus datos de destinatario. No se incorporan fotos, direcciones, códigos de seguimiento ni valores del ejemplo al catálogo del teléfono.

## Condiciones de aplicación

En la MISMA captura debe existir una detección visual DHL y ninguna señal visual de otro transportista. La marca comercial Amazon puede coexistir con DHL. El detector encuentra cuatro componentes en L, con orientación y posiciones coherentes y espacio interior. Dos bloques posibles, una esquina ausente, un marco cerrado, falta de contraste o una marca diferente dan resultado desconocido.

Se exige la misma ventana de destinatario estable en dos capturas distintas dentro de dos segundos. Se recorta el interior directamente sobre NV21, conserva rotación/crominancia y usa el analizador OCR existente. Se utiliza una sola llamada OCR nativa por observación; el resultado todavía requiere repetición en imágenes frescas.

La detección visual de logotipos se comparte entre la sesión y esta guía para evitar realizarla dos veces en la misma imagen. Un modelo propio reconocido tiene prioridad. Tras como máximo tres lecturas dirigidas se intercala la política general, también al alternar guía DHL y modelo propio. Un recorte incompleto o error vuelve a general. Los cambios de recorrido/editor invalidan votos y resultados pendientes.

La lectura general sigue reconociendo marcas por texto o logotipo. Para activar específicamente esta guía automática se exige logotipo visible en la captura actual; si el logo no se detecta, se conserva el OCR general. Las esquinas por sí solas no identifican un operador.

El diseño y el logotipo identifican una marca/red visible. No confirman la persona jurídica de última milla, el tipo de servicio ni el código de seguimiento. El país se reconoce en la última línea del bloque para los nombres soportados y se muestra como dato leído. Dentro de este bloque positivo, una dirección sin «Calle» puede tomarse de la línea inmediatamente anterior al CP si contiene letras y número y no es una referencia. El texto original se conserva, sin inventar un prefijo ni validar la calle o el portal. En el lector general esta regla no se aplica. El país se lee dentro del bloque; la configuración postal de esta prueba sigue siendo España. El ejemplo de Países Bajos sirve para geometría y no valida una dirección española.

## Editor manual ampliado

Nombre y operador pasan al panel **Operador y nombre** de la barra superior. El lienzo ocupa el espacio restante entre un selector de zona compacto y la barra de guardado. No aparece un formulario permanente encima de la foto.

- **+ / −**: ampliar o reducir alrededor del centro; límite 8×.
- **Mover / Marcar**: en Mover se desplaza y amplía con gestos; en Marcar se selecciona sobre la imagen ampliada.
- Arrastrar o tocar primero una esquina y después la opuesta dibuja la misma zona normalizada.
- **Ver etiqueta completa** restablece la vista.
- Las líneas mantienen grosor visual al ampliar. La primera esquina tiene un indicador visible.
- Cambiar orientación o tamaño del lienzo reajusta la vista; las zonas conservan coordenadas de imagen.
- El panel de datos admite desplazamiento con teclado y pantallas pequeñas. Se puede volver a abrir sin perder las zonas.
- Guardar sigue esperando a la escritura; un fallo conserva el trabajo para reintentar.

Las plantillas personales existentes conservan el mismo almacén versionado y contenido. No se cambia la base SQLite principal ni la referencia postal.

## Evidencia y verificaciones

El detector de logotipo y las cuatro esquinas reconocieron tanto el ejemplo limpio aportado en este turno como la fotografía real DHL anterior. Rectángulos internos normalizados en esas imágenes, expresados como x, y, ancho y alto:

| Muestra | Interior detectado |
| --- | --- |
| Ejemplo limpio | 0,040625; 0,10625; 0,846875; 0,145833 |
| Foto real | 0,111111; 0,15625; 0,774074; 0,100000 |

En ambos casos el destinatario queda dentro y el remitente y los códigos quedan fuera. Esto valida la localización sobre esas dos imágenes, no la exactitud del OCR nativo, la generalización a toda DHL ni el rendimiento con vídeo.

Se añaden catorce pruebas Dart: geometría, datos variables, trazos finos, señales de marca, esquina ausente, marco cerrado, ambigüedad, capturas frescas, movimiento propiedad del búfer del trabajador, extracción contextual, país extranjero y repetición de la dirección sin prefijo de vía. Se mantienen las 473 pruebas previas y sus 28 omisiones. El análisis estático usa las dependencias fijadas y las fuentes oficiales del framework.

La suite de widgets incluye las tres pruebas anteriores y cuatro nuevas: área útil en 360×740, panel plegable, selección por esquinas, coordenadas al ampliar y disposición horizontal (el panel se verifica junto con el área útil). Debe ejecutarse con el motor Flutter en el Mac; no se ejecutó ese motor aquí.

## Instalación y prueba física

`riderbiz_modelos_etiquetas_v2.py --run` admite partir de la revisión postal RB-OCR-022 o del instalador de modelos RB-OCR-023. Comprueba versiones, hace copia previa y ejecuta formato, análisis y toda la suite Flutter antes de abrir la cámara.

La pantalla indica **DHL preconfigurado** y cuenta aparte los modelos propios. Mostrar la etiqueta DHL completa y su logotipo. En revisión debe aparecer **DHL Parcel Connect · destinatario esquinado** cuando la guía haya intervenido. No es necesario entrar en el editor para probar esta variante.

Comprobar con otros paquetes y variar posición, luz, distancia, arrugas y perspectiva; tapar una esquina o cambiar de operador debe devolver la lectura al modo general. No se promete mejora de tiempo antes de medirla en el dispositivo.

Se conservan `--check`, `--run-base`, `--restore` y `--organize-logs`. Todos los registros del usuario se añaden en **Escritorio/registros**. Restaurar fuentes no borra modelos personales del teléfono. La copia de fuentes y los datos personales ya existentes se conservan bajo las comprobaciones del instalador.
