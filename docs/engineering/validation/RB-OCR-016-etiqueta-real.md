# RB-OCR-016 — Prueba de texto en etiqueta real

Fecha: 2026-10-30. Estado: experimental; pendiente de prueba física.

## Evidencia y alcance

Fotografía aportada: etiqueta0_222544.jpg. Presenta pérdida irregular de tinta,
pliegues diagonales y verticales, sombras y un símbolo de Amazon en un gran
recuadro inferior. La marca visible no identifica por sí sola al transportista
contratado ni al operador efectivo de última milla. Los tres símbolos 2D no
se han decodificado. Ningún código impreso se declara identificador de envío.
La fotografía, sus datos personales y una transcripción no se incluyen en el
instalador ni en los casos de prueba.

Se añade un punto de entrada separado: lib/real_label_probe_main.dart.
Requiere Android y ENABLE_REAL_OCR_PROBE=true. Se mantienen intactos el punto
de entrada sintético, sus validadores, contador y control de duplicados.
La compilación de esta prueba sustituye temporalmente el ejecutable instalado
en el teléfono, aunque no modifica el código de la prueba anterior. Restaurar
los archivos del instalador no reinstala una APK previa.

## Comportamiento

La cámara usa la ruta NV21 ya probada y ResolutionPreset.high (solicitud de
1280x720); el registro confirma la geometría real. Se conserva la iluminación
automática por defecto y su menú circular, la alternancia original/contraste
local y un reconocimiento a la vez. No se cambia el control de exposición en
esta revisión, para mantener una comparación interpretable con las pruebas
anteriores. La mejora del deslumbramiento inicial queda pendiente.

El motor OCR existente produce texto que se analiza sin exigir marcadores
sintéticos. Sólo se proponen campos que aparecen en esa lectura: dirección
con un prefijo reconocido, CP español con forma válida y localidad/provincia
adyacente. El CP no se comprueba contra una base postal. Una línea anterior
a la dirección puede proponerse como destinatario, siempre como candidato.
Las relaciones se basan en orden de líneas, no en coordenadas de bloques;
no se demuestra identificación general del destinatario o remitente.

Dos calles o dos CP impiden confirmar la dirección. Campos ausentes o letras
ilegibles no se reconstruyen. No se unen campos de imágenes incompletas.
La misma dirección completa debe aparecer en dos llamadas OCR distintas,
dentro de 2 s y con igual rotación; una contradicción, lectura parcial, error,
pausa o reinicio invalida la confirmación. La repetición no demuestra que el
texto sea correcto. No se identifica un paquete ni se incrementa un contador.

La pantalla muestra DIRECCIÓN REPETIDA · REVISA cuando corresponde. El botón
Revisar texto permite detener la cámara y examinar tanto campos candidatos
como el texto completo, incluso en una lectura parcial. Nueva prueba elimina
el resultado anterior y abre otra sesión con luz automática.

Marca por texto sólo se propone si aparece literalmente AMAZON. El símbolo
de la sonrisa, el diseño y los códigos no se clasifican en esta prueba.
Transportista e identificador único de envío siempre quedan sin confirmar.
No hay aprendizaje automático con la fotografía, registro en base de datos,
decodificación de códigos, clasificación visual de logotipos ni alta operativa.

## Datos y medición

El texto y los candidatos se mantienen en memoria para su revisión local.
El nuevo módulo no escribe texto ni imágenes en archivos, registros o red.
Los diagnósticos propios sólo incluyen tamaños, rotación, variante, tiempos,
cantidades de campos y estados; los errores nativos no se imprimen.
La ampliación Ver todo el texto reconocido muestra datos en el teléfono:
evitar incluir esa pantalla en una grabación que no se quiera compartir.

REAL_OCR_PROBE registra cada resultado y su estado; REAL_OCR_PIPELINE registra
preparación más reconocimiento. Los tiempos de repetición se miden desde la
primera observación completa del candidato, no desde la entrada del papel en
cámara. Usar vídeo para medir el tiempo visible hasta la señal de revisión.

## Ejecución

Desde riderbiz/apps/mobile:

    python3 ~/Downloads/riderbiz_prueba_etiqueta_real_v1.py --run

El instalador añade exclusivamente archivos nuevos, verifica dependencias
previas y crea una copia con manifiesto. --run aplica formato, análisis Flutter
y test/features/label_ocr antes de abrir la cámara. El terminal se guarda por
sesiones en Escritorio/riderbiz_etiqueta_real_720.txt. Si no existe Escritorio,
se usa apps/mobile y se imprime la ruta. --run-detail solicita la resolución
1920x1080 y guarda riderbiz_etiqueta_real_1080.txt. --check valida sin cámara.
--restore RUTA_COPIA retira sólo archivos instalados que no hayan cambiado.

Para esta etiqueta, acercar la zona superior que contiene dirección, localidad
y CP, manteniéndolos enteros y enfocando la etiqueta física. Pulsar Revisar
texto y comprobar cada candidato contra el papel. Si permanece parcial, revisar
también el texto completo: esto distingue pérdida de reconocimiento y límites
del analizador. No aplanar ni reparar la muestra antes de esta prueba inicial.
Repetir en detalle únicamente si la pérdida de caracteres lo justifica.

## Verificación local y límites

Las pruebas del analizador y sesión usan ejemplos inventados: formato real,
ambigüedad, referencias que no son CP, texto irreconocible, límites de tamaño,
dos observaciones, contradicción, rotación, caducidad, reloj, descarte durante
ocupación, resultados tardíos, eliminación de referencias y privacidad de errores.
El arnés Dart sustituye únicamente flutter_test por package:test en las pruebas
de estos dos módulos sin dependencias Flutter. No ejecuta ML Kit ni cámara.

Resultado local: 18 pruebas del analizador y la sesión superadas; nueve
comprobaciones Python del instalador superadas, incluidas restauración exacta,
conservación de archivos existentes, colisiones, cambios posteriores y bloqueo
de apertura de cámara cuando falla el análisis. El análisis de los módulos y
del punto de entrada en el arnés descrito no presenta incidencias.

Se analiza además el punto de entrada contra Flutter y camera 0.12.2, con
dobles locales del adaptador nativo y selección de fotogramas, y las interfaces
de frame y vista previa conservadas. Esos dobles no se distribuyen. El análisis
completo del repositorio, la suite Flutter y la compilación Android deben
superarse en el Mac; los resultados locales no sustituyen esa validación.

Referencia primaria consultada: Google ML Kit, Text Recognition v2 / Android,
https://developers.google.com/ml-kit/vision/text-recognition/v2/android
(2026-10-30). La precisión depende de píxeles por carácter y enfoque;
esta evidencia única no prueba cobertura general de etiquetas europeas.
