# RB-OCR-026 · Extracción del bloque textual DHL Parcel Connect

Fecha: 2026-10-31. Corrección basada en el texto OCR real aportado por el usuario.

## Fallo reproducido

La captura de las 19:13 muestra que el OCR obtiene el destinatario, una dirección sin prefijo de vía, CP/localidad y SPAIN. La revisión los dejaba pendientes porque el analizador general solo detectaba calles con prefijos como «Calle», mientras que la interpretación por posiciones estaba reservada al recorte visual. El modelo visual no intervino en esa observación.

Se reprodujo el texto completo exacto en un banco local: antes faltaban destinatario y dirección y `hasAddress` era falso; después ambos campos se extraen y la dirección puede entrar en el consenso. La reproducción exacta se utiliza como comprobación privada. Los tests entregados usan datos personales y referencias de ejemplo con la misma estructura, sin incorporar los valores reales como constantes del modelo.

## Cambio

Se reconoce una plantilla textual específica de DHL Parcel Connect. Requiere una única cabecera DHL PARCEL CONNECT en la parte superior, admite una cabecera partida en líneas y conserva el sufijo de producto que acompaña a CONNECT.

La plantilla busca el final del área de dirección antes de los rótulos de datos logísticos o del final de la observación. La última línea de esa área debe ser el país de destino España, y la anterior debe contener un único CP español seguido de localidad. Las dos líneas anteriores son los candidatos de dirección y destinatario, sujetos a controles de contenido. Deben existir filas de remitente entre la cabecera y ese bloque.

Solo ese bloque pasa al analizador contextual. El texto completo reconocido se conserva en **Ver todo el texto reconocido**. No se cambia una dirección a «Calle …», no se obtiene el destinatario de un perfil y no se copia ningún campo de la etiqueta de ejemplo.

Los códigos de encaminamiento y referencias posteriores al país no cuentan como otro código postal del destinatario. Un CP del remitente no reemplaza al del destino. Si falta una delimitación fiable, aparece un destino extranjero, faltan datos de dirección o se observan dos etiquetas DHL, no se fuerza esa plantilla. En una etiqueta DHL identificada cuyo bloque no puede aislarse, tampoco se toma como destino una calle del remitente por tener un prefijo conocido.

La revisión muestra **Modelo de texto: DHL Parcel Connect · bloque de texto**, diferenciándolo de un recorte visual enseñado. El operador sigue identificado por el texto observado; no se presenta como logotipo detectado. La confirmación requiere capturas distintas y conserva las comprobaciones postales y de coherencia.

Cuando el texto general ya contiene todos estos campos, no se necesita otra llamada OCR para extraerlos. Las vías de recorte visual y recuperación de RB-OCR-025 continúan disponibles para otras observaciones. Se conservan el editor ampliado, los modelos propios, los datos opcionales sin bloqueo y el guardado del recorrido.

## Verificación

Se añaden 12 pruebas: estructura observada, valores personales distintos, remitente español y extranjero, códigos de encaminamiento, cabecera partida, otro operador, dos etiquetas, país ausente/contradictorio, referencias, línea sin número y confirmación en dos observaciones sin logotipo. Se ejecuta además el banco completo anterior y el análisis estático con los paquetes fijados.

La corrección valida la extracción sobre texto, incluido el texto exacto de la captura. No equivale a una validación nueva del motor Flutter, la cámara o ML Kit físico. El instalador acumulativo v4 ejecuta formato, análisis y la suite Flutter completa en el Mac antes de abrir la cámara.

## Uso

Descargar `riderbiz_modelos_etiquetas_v4.py` y ejecutar con `--run` desde `apps/mobile`. Admite las revisiones previas reconocidas, hace copia de fuentes y conserva las protecciones ante cambios ajenos. Los registros del usuario siguen en **Escritorio/registros**.

Probar la etiqueta DHL. La revisión debe mostrar destinatario y dirección tal como los obtiene el OCR, y el nombre del modelo textual cuando se use esta vía. Una dirección extraída sigue siendo un candidato; no valida el portal ni registra una entrega por sí sola.
