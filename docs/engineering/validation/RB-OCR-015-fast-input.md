# RB-OCR-015: entrada OCR con resoluciones alternas

Fecha: 2026-10-30. Estado: experimental; pendiente de comparación física.

## Problema observado

Samsung SM-G973F, Android 12: NV21 1920x1080, mejora local 86–105 ms y
OCR nativo 265–501 ms en los intentos registrados. La grabación grabacion2.mp4
muestra aceptación de las dos referencias sintéticas y contador 0→1→2.
Parte de la demora corresponde a intentos con operador o destino ausentes.
Estos datos no permiten estimar un porcentaje de mejora de esta revisión.

## Cambio

`OCR_FAST_INPUT=true` habilita dos imágenes con lado mayor limitado a 1280
píxeles, seguidas por una a resolución de captura. Para 1920x1080, la ruta
rápida produce 1280x720 (55,6 % menos píxeles); esto no equivale a una reducción
demostrada del tiempo total. La opción es false por defecto y requiere
`OCR_DIRECT_FRAMES=true` para esta ruta. La cámara y su vista previa conservan
la resolución de captura.

Se interpola la imagen NV21 completa, sin recortar bordes: luminancia y los
canales V y U se procesan por separado. No se cambia la rotación. El cambio
de tamaño y, cuando corresponde, la mejora local se ejecutan juntos fuera
del hilo de interfaz. Las imágenes ya menores no se amplían. Si falla la
preparación, se usa el original. Los búferes temporales se borran al terminar.

Un intento de detalle cada tres conserva oportunidades para texto pequeño;
la secuencia de seis intentos incluye detalle original y detalle mejorado.
Es una alternancia fija, no una selección adaptada a la confianza del OCR.
La reducción puede perjudicar letras pequeñas o deterioradas. La ruta de
detalle limita ese riesgo, pero no demuestra equivalencia de precisión.

No se alteran el validador sintético, las confirmaciones entre imágenes
distintas, la ventana temporal, la deduplicación, el contador, los tiempos de
avisos o el control de iluminación. No hay cola de imágenes antiguas ni
reconocimiento paralelo. Esta revisión no incorpora lectura de etiquetas
reales ni identificación visual de operadores.

## Medición y validación

Con diagnósticos y ruta rápida, OCR_PREPROCESS, OCR_INPUT y OCR_PIPELINE se
registran por intento. OCR_INPUT contiene tamaño, rotación y tiempo del reloj
de sesión; OCR_PIPELINE contiene preparación más reconocimiento y variación
del contador. No se registran imágenes, direcciones ni texto OCR. Los tiempos
no representan el momento de entrada de la etiqueta en cámara. Los antiguos
OCR_GATE y OCR_NATIVE conservan su muestreo; asociar sólo muestras iguales.

Pruebas incluidas: secuencia de detalle, cobertura original/mejorada, geometría
horizontal/vertical/4:3, preservación de originales, interpolación separada Y/V/U,
marcas en cuatro esquinas, equivalencia de mejora local, geometría inválida y
equivalencia del trabajador con preservación del búfer del llamante.

El instalador verifica el código previo, conserva copia y permite restauración.
`--run` ejecuta formato, análisis Flutter y la suite test/features/label_ocr
con las opciones de esta prueba. Sólo abre la cámara si pasan los controles.
La ejecución completa del repositorio se realiza en el Mac del usuario;
los resultados de una prueba aislada no sustituyen esa validación.

Comprobación local: análisis del módulo sin incidencias; 21 pruebas Dart
superadas (12 nuevas de entrada rápida y 9 previas de imagen/iluminación).
Se ejecutaron sin red, con las mismas funciones y aserciones de los archivos
Flutter entregados; el arnés sustituyó únicamente flutter_test por package:test.
Nueve comprobaciones Python del instalador superadas: origen conocido,
colisiones, repetición, restauración exacta, protección de cambios posteriores,
secuencia de controles antes de cámara, modo comparativo y codificación ASCII.
No se ha ejecutado ML Kit ni medido rendimiento en el Samsung desde este entorno.

Comparar con OCR_FAST_INPUT=false y true, manteniendo dispositivo, encuadre,
luz, referencias y opciones restantes. Usar Nueva prueba para reiniciar
deduplicación y alternar el orden A/B para reducir sesgos de calentamiento.
Medir tiempo hasta aceptación, intentos incompletos, duplicados y lecturas
correctas, además del coste por intento. Si empeora la precisión o el tiempo
hasta aceptación, desactivar la opción o restaurar la copia; no relajar campos.

Referencia primaria: Google ML Kit, Text recognition v2 / Android,
https://developers.google.com/ml-kit/vision/text-recognition/v2/android
(consultada 2026-10-30): equilibrar dimensiones, detalle de caracteres y latencia;
descartar fotogramas recibidos durante un reconocimiento en curso.
