# RB-OCR-013 · Captura para impresión irregular y papel arrugado

Fecha: 27 de octubre de 2026. Estado: implementación experimental preparada;
pendiente de aplicación, análisis y pruebas en el repositorio de Danny y de
validación física en el Samsung SM-G973F. No acredita uso con etiquetas reales.

## Evidencia y decisión

Danny indica que las etiquetas de los operadores tienen impresión débil,
letras irregulares y arrugas. Una hoja sintética bien impresa no representa
esas condiciones. Se adopta la calidad del papel real como condición de
evaluación; no se rebajan las comprobaciones de los datos para elevar aciertos.

El registro compartido contiene varios procesos y aperturas, y registra solo
las primeras muestras y cada décima. Sin marcas temporales completas no permite
calcular latencia de extremo a extremo, percentiles o tasa general de acierto,
ni asignar todas las muestras vacías a un problema concreto.

En el proceso 16152, las muestras 60 y 80 contienen los indicadores de todos
los campos requeridos, pero falta el aviso completo de muestra ficticia.
En el proceso 19122, las muestras 20 y 30 siguen sin línea de operador: deben
seguir rechazándose. Los tiempos nativos muestreados de 90–983 ms no equivalen
al tiempo desde presentar el papel hasta LEÍDO. El tiempo de un candidato del
consenso móvil tampoco equivale a esa medida.

## Implementación

OCR_ENHANCE_LUMA=true, junto con OCR_DIRECT_FRAMES=true, alterna una captura
original y otra captura nueva con corrección local. Nunca produce dos votos
de dos versiones del mismo fotograma. Mantiene el enfoque y exposición
automáticos y la resolución de la revisión anterior.

La corrección estima el fondo en una cuadrícula de hasta 8 por 8 zonas,
normaliza su iluminación y aplica contraste limitado, con interpolación
bilineal para evitar saltos entre zonas. Ganancia máxima 2; contraste 1,20;
las zonas casi negras permanecen sin amplificar. Solo cambia la luminancia
Y de NV21 compacto: no cambia coordenadas, giro, tamaño, crominancia VU ni
datos de la etiqueta. Es normalización de fondo; no es CLAHE, dewarping,
reconstrucción de letras, superresolución ni corrección de texto.

El procesamiento se ejecuta fuera del hilo de interfaz. Hay un solo trabajo
en curso, sin cola de fotogramas antiguos. Si falla la corrección o la
geometría no es compatible, se entrega el original. Al finalizar, cambiar de
sesión o cerrar la cámara, un resultado pendiente no puede entrar en una
sesión nueva. Se borran los buffers temporales tras su uso.

OCR_AUTO_LIGHT=true muestra Automática / Encendida / Apagada. Automática
enciende iluminación continua tras al menos dos observaciones oscuras
durante 400 ms, estimadas mediante p70 de luminancia central menor que 80.
Una vez encendida permanece así durante esa sesión para evitar parpadeo por
su propia luz. Cambiar modo o reabrir cámara reinicia la política. Son
umbrales iniciales, pendientes de calibración en el teléfono. Se puede apagar
para evitar reflejos en plástico o papel satinado. Una cámara sin soporte
de luz no interrumpe OCR. Al soltar la cámara se intenta apagar antes de
liberarla, después de terminar cualquier petición de luz pendiente.

Los tres cambios son optativos mediante opciones de compilación; no se
modifican dependencias, extracción de campos reales ni iconos. Se conservan
el consenso, deduplicación, contador, lectura inmediata del siguiente paquete,
avisos de 2 s y zona de 5 s.

## Aislar la restricción del aviso sintético

OCR_VISIBLE_FIXTURE_GATE=true solo opera con ENABLE_SYNTHETIC_OCR=true.
Permite validar una muestra con el aviso pequeño incompleto únicamente
si en esa misma captura están TODOS los campos ficticios completos, sin
conflictos: GLS, SYN de seis cifras, PERSONA SINTETICA, VIA SINTETICA,
CP 00000, LOCALIDAD SINTETICA y ES. Unidad sigue siendo opcional, pero
no puede estar duplicada. Los límites, ambigüedad y datos repetidos siguen
aplicándose. Continúan haciendo falta dos observaciones para confirmar.
Si el aviso completo existe, se mantiene la ruta estricta anterior.
El método público parse continúa exigiendo el aviso como antes.

Este ajuste aísla una restricción del ensayo. No mejora la imagen y no convierte
el lector sintético en un extractor para etiquetas reales de GLS u otros
operadores. Una muestra sin operador, referencia o datos obligatorios continúa
sin autorizar una lectura. No se inventan ni completan campos desde la referencia.

## Verificación realizada y sus límites

Entorno aislado: Flutter 3.47.8 / Dart 3.13.7, camera 0.12.2 y
google_mlkit_text_recognition 0.17.1. Análisis de las fuentes cambiadas sin
incidencias. 56 pruebas Flutter superadas con opciones apagadas y 56 con las
opciones de ensayo activadas. Incluyen 24 casos del filtro sintético,
9 de imagen/política de luz, 4 de control y accesibilidad y 19 regresiones
de animación/interfaz. El identificador de operador existente se sustituye
por un doble SOLO en el entorno de comprobación; ese doble no se distribuye.
No es una compilación Android ni una ejecución del repositorio completo.
Además, los 24 casos del filtro pasan con OCR_VISIBLE_FIXTURE_GATE=true
y ENABLE_SYNTHETIC_OCR apagado: el atajo continúa deshabilitado.
Los fotogramas de los tests de imagen son matrices de luminancia conocidas,
no una medición del reconocimiento de letras por ML Kit.

Se verifica integridad de NV21, conservación del original, geometría inválida,
isolate, reducción numérica de sombra, contraste, alternancia, encendido
persistente, reinicio, opciones de luz, accesibilidad y tiempos de animación.
La integración de cámara, flash real, suspensión/reanudación, temperatura,
consumo y exactitud OCR permanecen pendientes de comprobación física.

El instalador verifica primero todos los archivos, acepta las variantes
conocidas de formato y corrección de llaves de motion v1, crea copia previa,
es repetible y permite --restore RUTA_COPIA. No sobrescribe versiones
desconocidas ni cambios posteriores al restaurar.

## Aplicación y validación en el Mac

Desde el repositorio o apps/mobile:

    python3 "$HOME/Downloads/riderbiz_ocr_etiquetas_dificiles_v1.py"

Después, desde $HOME/Developer/riderbiz/apps/mobile, ejecutar formato sobre
los archivos indicados por el instalador, fvm flutter analyze y las pruebas
de test/features/label_ocr. Ejecutar primero sin las opciones nuevas, después
con las opciones de captura anteriores y:

    --dart-define=OCR_ENHANCE_LUMA=true
    --dart-define=OCR_AUTO_LIGHT=true
    --dart-define=OCR_VISIBLE_FIXTURE_GATE=true

Mantener ENABLE_SYNTHETIC_OCR, OCR_DIAGNOSTICS, OCR_DIRECT_FRAMES,
OCR_HIGH_DETAIL, OCR_TEMPORAL_FIELDS, OCR_FAST_CAPTURE en true y
SYNTHETIC_OCR_ZONE=A. Abrir cámara solo si análisis y pruebas terminan bien.

## Comparación física necesaria

Usar copias de las mismas referencias sintéticas con: impresión normal,
contraste reducido, impresión irregular controlada, arrugas leves con sombra,
luz baja, reflejo y movimiento habitual. No dañar etiquetas de envíos activos.
Mantener distancia, tamaño de letra y encuadre equivalentes; variar un factor
por vez. Alternar orden de las pruebas para reducir sesgo de calentamiento.
Comparar al menos 10 presentaciones por condición con y sin corrección,
manteniendo fijo el filtro sintético en ambas series. Evaluar la luz aparte.

Medir desde que la etiqueta está presentada y encuadrada hasta LEÍDO:
mediana y p95, porcentaje de lecturas exactas, errores de campos, rechazos,
duplicados, tiempo agotado a los 10 s y calentamiento en sesión continua.
Contar también los intentos sin lectura. Objetivo propuesto: bajar latencia
y rechazos sin aceptar datos incorrectos; no es un resultado acreditado.
Rechazar la opción para una condición si empeora datos o latencia.

Para evaluar operadores reales, hacen falta formatos y muestras anonimizadas
con valores esperados, y una ruta de extracción real implementada y validada.
La tinta ausente, letras tapadas o dobleces fuertes pueden requerir otro
encuadre, aplanar una copia de prueba o entrada asistida; este cambio no
garantiza recuperación.

OCR_OPTIONS documenta las opciones; OCR_PREPROCESS registra variante y coste
de preparación; OCR_LIGHT documenta soporte y estado; OCR_GATE mantiene
indicadores sin contenido del destinatario. El muestreo de estos registros
no permite por sí solo calcular percentiles de la sesión.

Referencias técnicas:
https://developers.google.com/ml-kit/vision/text-recognition/v2/android
https://pub.dev/documentation/camera/latest/camera/CameraController/setFlashMode.html
https://pub.dev/documentation/camera/latest/camera/FlashMode.html
