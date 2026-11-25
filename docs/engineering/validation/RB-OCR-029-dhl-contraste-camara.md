# RB-OCR-029 · Recuadro DHL con contraste de cámara

Estado: verificado con fotogramas de la grabación y pruebas automatizadas.
Confirmación del OCR en el teléfono pendiente. Fecha: 2026-10-31.

## Evidencia nueva

La grabación Screen_Recording_20261031_234746.mp4 dura unos 27 segundos.
La cámara muestra la etiqueta, y DHL aparece identificado por logotipo en
varios momentos. No aparecen campos de dirección: la pantalla sigue indicando
«Buscando texto». En RB-OCR-028, una vez identificado DHL, el OCR de dirección
espera a la localización estable de las cuatro esquinas. El bloqueo se produce
antes de reconocer el texto del recuadro.

El resultado se reproduce con fotogramas de la grabación: el entorno oscuro
domina el percentil inferior del histograma y las esquinas impresas son grises,
no negras. En un fotograma de diagnóstico, el intervalo es 0–178 y el umbral
anterior 62,3. Ese umbral deja visible solo una de las cuatro esquinas para el
algoritmo. Esto explica por qué reconocer la marca no desbloqueaba la dirección.
La grabación contiene la interfaz y compresión de vídeo; no sustituye los
fotogramas NV21 originales de la cámara ni una prueba nueva del dispositivo.

## Corrección

Se evalúan dos segmentaciones de la misma imagen, a 0,35 y 0,55 del intervalo
de contraste. Se conservan los controles de forma de L, tamaño de los brazos,
posición, cuatro esquinas coherentes y geometría estable entre capturas.

Si una segmentación encuentra varias ventanas, no se escoge una. Si las dos
encuentran ventanas en posiciones diferentes, tampoco se selecciona una por
conveniencia. Una segmentación puede recuperar esquinas que la otra no veía.
No se modifica la imagen de entrada ni se almacena el contenido personal.

La política de zonas continúa igual: una vez identificado este modelo DHL,
solo se hace OCR del interior del recuadro y, cuando sea necesario, de la
cabecera del operador. No hay una vuelta a OCR de la hoja completa al perder
las esquinas. Se conservan dos lecturas frescas y coincidentes para confirmar,
incluido el destinatario. Provincia y barrio ausentes no bloquean la lectura.

## Información visible durante la prueba

Se dibuja un contorno turquesa sobre el interior que se va a leer. Este
contorno muestra localización del recuadro; no equivale a datos confirmados.
Se coloca dentro de la misma transformación de la previsualización para que
el recorte visual de la cámara no desplace su posición.

La pantalla distingue «Buscando recuadro», «Estabilizando recuadro»,
«Identificando operador» y «Leyendo recuadro». Cuando ya hay datos, se conserva
«Datos leídos · confirmando» o el estado de lectura aceptada, según corresponda.

## Comprobaciones

Se muestrean nueve fotogramas a intervalos de tres segundos. El detector previo
no encuentra el recuadro en ninguno; el actualizado lo localiza en siete. En
los dos últimos no se fuerza una ventana. La localización también se comprueba
en el fotograma usado para el diagnóstico, y las fotos de referencia anteriores
siguen siendo parte de la comprobación geométrica.

Se añaden ocho pruebas con escenas de cámara simuladas: tinta gris sobre papel
con entorno oscuro, variación del histograma, esquina ausente, marco cerrado,
dos ventanas, tinta sin contraste suficiente, conservación de los píxeles y
una segunda ventana gris que un umbral más oscuro no muestra. El banco completo
da 548 pruebas de lógica superadas y 28 omitidas. El análisis estático utiliza
las dependencias fijadas. Las pruebas del instalador verifican actualización,
restauración, protección de cambios del usuario y validación antes de cámara.

No se ha ejecutado aquí el motor Flutter ni ML Kit en el Samsung. La
localización en la grabación demuestra la corrección geométrica reproducida,
no una lectura completa y confirmada en el teléfono.

## Instalación y resultado esperado

Ejecutar riderbiz_modelos_etiquetas_v7.py --run desde apps/mobile. El instalador
acumulativo hace copia previa y ejecuta formato, análisis y toda la suite
Flutter antes de abrir la cámara. Conserva modelos y configuración postal y
guarda el registro en Escritorio/registros. El diagnóstico identifica RB-OCR-029.

Al enfocar deben aparecer el contorno y después los datos de destinatario y
dirección. La aceptación requiere dos lecturas frescas coincidentes. Una nueva
grabación permitirá comprobar tanto esa secuencia como los campos leídos.
