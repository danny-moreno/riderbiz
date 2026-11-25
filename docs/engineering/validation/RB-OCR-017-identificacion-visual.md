# RB-OCR-017 — Identificación por texto o logotipo

Fecha: 2026-10-30. Estado: piloto integrado en la captura de etiqueta real;
pendiente de validación física en Samsung SM-G973F (RF8M204LPGA).
Catálogo de formas: RB-OP-VIS-20261030-v1.

## Decisión y comportamiento

RiderBiz obtiene candidatos de marca/red por dos vías independientes: palabras
reconocidas mediante OCR y comparación visual de la forma del logotipo. El logo
puede producir un resultado aunque no haya texto, el OCR falle o la dirección
esté incompleta. El detector se conecta a `real_label_probe_main.dart` mediante
`RealLabelProbeSession.detectLogos`. La dirección y el operador mantienen
confirmaciones separadas. Este piloto no registra paquetes ni modifica contadores.

Una señal compatible produce «candidato». La misma marca en dos capturas
distintas, consecutivas y separadas por no más de 2 s produce «repetido en dos
capturas». Texto y logo del mismo fotograma constituyen una sola observación.
Un cambio, ausencia, conflicto, reinicio o lectura cancelada no confirma una marca.
Repetición indica estabilidad; no representa exactitud estadística ni autorización
para registrar automáticamente un paquete.

Si las dos vías señalan transportistas distintos, se muestran señales diferentes
y candidatos para revisión. Si no hay una coincidencia admitida, queda sin
identificar. No se elige el operador más cercano a la fuerza.

La sonrisa de Amazon identifica la marca visible Amazon. Por sí sola no confirma
el transportista de última milla. Amazon puede coexistir como marca comercial
con una red transportista identificada, por ejemplo DHL. La marca, la entidad
jurídica, el servicio, la matrícula de marca y el transportista final siguen siendo
conceptos separados.

## Alcance del catálogo

| Vía | Marcas admitidas |
| --- | --- |
| Visual, 5 variantes | Amazon, DHL, CTT Express |
| Texto, 12 marcas | Amazon, DHL, CTT Express, GLS, Correos Express, Correos, SEUR, MRW, UPS, DPD, FedEx, InPost |

La vía textual usa tokens de marca, con límites de longitud y exclusión de líneas
de calle, correos electrónicos y URLs. «CTT» solo no se convierte en CTT Express.
No dispone de las cajas de texto del OCR para distinguir de forma completa el
remitente del transportista: el resultado sigue siendo un candidato visible.

El catálogo visual es pequeño y explícito. No incluye todos los logotipos de
Europa, no verifica inscripciones de marcas, no constituye un modelo neuronal
entrenado ni actualiza la base de datos de producción o el catálogo de Drive.
Agregar nuevas marcas exige referencias revisadas y pruebas independientes.

## Referencias y procedencia

Cada entrada conserva identificador, marca, relación de aspecto, máscara binaria
64 × 24, umbral, SHA-256 de la máscara y procedencia en
`visual_logo_catalog.dart`. El hash identifica la característica derivada, no
demuestra derechos de uso ni la inscripción de una marca.

| Variante | Referencia | Tipo |
| --- | --- | --- |
| amazon_smile | [Amazon, recurso de prensa](https://assets.aboutamazon.com/2e/d7/ac71f1f344c39f8949f48fc89e71/amazon-logo-squid-ink-smile-orange.png) | Silueta de sonrisa derivada de recurso oficial |
| dhl | [DHL, recurso oficial](https://www.dhl.com/content/dam/dhl/global/core/images/logos/dhl-logo.svg) | Silueta completa |
| dhl_core | Mismo recurso DHL | Región central de letras |
| ctt_express_horizontal | [CTT Express, recurso oficial](https://www.cttexpress.com/application/themes/images/logo_ctt_express.svg) | Forma horizontal |
| ctt_express_observed | EV-016, `20261027_225511.jpg`, ROI de logo [74, 644, 196, 744] | Referencia fotográfica experimental revisada |

La última variante procede únicamente del recorte del logo, sin nombre, dirección,
identificadores ni códigos de envío. Su fotografía de origen se utilizó para
construir la referencia; reconocerla de nuevo no es una validación independiente.
Las variantes oficiales y observadas no equivalen a una revisión jurídica de
activos para distribución pública. Esa revisión queda pendiente antes del
despliegue comercial del catálogo.

## Procesamiento y recursos

La entrada es el mismo NV21 utilizado por el OCR, con su rotación. Se crea una
miniatura de luminancia de lado máximo 480 px. Un isolate compara componentes,
agrupa trazos, corrige inclinación moderada y compara máscaras binarias con
tolerancia a pequeñas diferencias. Se rechazan barras, formas demasiado densas,
proporciones incompatibles y coincidencias visuales ambiguas. El umbral de
similitud no es un porcentaje de certeza.

Se limitan el catálogo a 32 variantes y los candidatos a 160 por umbral. El piloto
incluye cinco variantes. El límite de componentes admite logos grandes hasta
el 60 % de la altura de la miniatura; no garantiza reconocimiento de cualquier
tamaño, giro, arruga, oclusión o contraste. Logos recortados, verticales o demasiado
pequeños pueden quedar sin identificar. Las variantes CTT observadas son
especialmente experimentales.

OCR y comparación visual se esperan conjuntamente antes de liberar el fotograma;
ambas tareas se inician sin encadenar la comparación al resultado textual. La
comparación se ejecuta fuera del isolate de interfaz. La creación de la miniatura
y el arranque del trabajador añaden coste; no se ha medido aún en el teléfono.

No hay descargas ni subida de fotos durante la detección. El instalador distribuye
características compactas, sin fotografías privadas. Se limpian los buffers de
entrada y miniatura que controla la sesión cuando termina la lectura. El texto de
revisión existe en memoria y se descarta al limpiar/salir; no se añade a los logs.
`REAL_OPERATOR` registra solo muestra, marca, fuente, repetición, conflicto,
número de coincidencias y tiempos. Las fotos no alimentan aprendizaje automático
ni altas silenciosas del catálogo.

## Verificación disponible y límites

Se ejecutaron pruebas de lógica en Dart con las mismas implementaciones y
aserciones, sustituyendo únicamente la importación de `flutter_test` por `test`
en un entorno aislado sin cámara. Cubren las dos vías, conflictos, marcas
comerciales, repetición, errores, cancelación, privacidad de logs, rotación NV21,
tamaños, inclinación leve, sombras y negativos sintéticos de barras/códigos/ruido.
Resultado local: 59 pruebas Dart superadas (18 previas y 41 de identificación),
análisis estático sin incidencias y 12 pruebas del instalador superadas.
Las escenas sintéticas derivadas del catálogo son pruebas funcionales de
regresión, no medidas de precisión con operadores desconocidos.

Se ensayaron además las cuatro fotografías aportadas (DHL, CTT y dos vistas del
mismo paquete Amazon). La ruta NV21 reconstruida a 1280 × 720 con rotación 90°
obtuvo las marcas esperadas. Esto no reproduce una cámara en directo ni acredita
una tasa de acierto: hay solo tres etiquetas físicas y la muestra CTT es de
inscripción. Los tiempos del ordenador no se extrapolan al Samsung.

La pantalla y las API Flutter/camera se analizaron estáticamente en un entorno
con adaptadores nativos de prueba. El análisis y las pruebas Flutter completos
del proyecto se ejecutan en el Mac mediante el instalador y deben pasar antes
de abrir la cámara. La ejecución nativa, estabilidad, coste por lectura y falsos
positivos de campo siguen pendientes. La mejora del destello inicial de exposición
al activar la linterna sigue pendiente en una tarea distinta.

## Instalación y prueba física

Requiere la revisión anterior RB-OCR-016 de captura real y sus dependencias.
El instalador comprueba versiones antes de escribir, crea una copia previa,
se detiene ante código desconocido y permite restaurar solo sus cambios.

```bash
cd "$HOME/Developer/riderbiz/apps/mobile"
python3 -u "$HOME/Downloads/riderbiz_detector_operador_v1.py" --run
```

`--run` conserva el modo nativo 720, lectura directa, mejora de luminancia y luz
automática. `--run-detail` usa la resolución alta. `--check` instala y valida sin
abrir cámara. `--run-text` desactiva solo la comparación visual para control.
El modo sintético y su puerta de fixture permanecen desactivados en esta prueba.

Enfocar la etiqueta completa, incluyendo el logo (la sonrisa Amazon está abajo).
Comprobar «Amazon · logo · repetido en dos capturas» aunque no se lea la palabra
Amazon. Probar después DHL, CTT Express y etiquetas ajenas al catálogo, papel
vacío y códigos sin logo. Registrar desacuerdos y fallos sin forzar identificación.
Guardar muestras independientes antes de ampliar cobertura o aceptar registro
automático. No utilizar esta prueba como confirmación de la dirección o del
transportista de última milla.

El registro se añade a `riderbiz_operador_visual_720.txt` o `1080.txt` en Escritorio
(carpeta mobile si no existe Escritorio). El control textual usa
`riderbiz_operador_texto_720.txt`. Ctrl+C finaliza la captura. Cada ejecución añade
una nueva sesión; no se deben mezclar sus tiempos al comparar.
