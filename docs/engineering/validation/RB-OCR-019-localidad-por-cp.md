# RB-OCR-019 — Propuesta de localidad y provincia mediante código postal

Fecha: 2026-10-30. Estado: piloto local para etiquetas de España; ejecución
Flutter completa y validación física pendientes. Amplía RB-OCR-018.

## Evidencia y causa

La captura aportada muestra un CP reconocido y el texto de localidad/provincia
separado en líneas, con errores de OCR. El parser anterior no validaba topónimos
contra una base geográfica. Al buscar vecinos del CP podía considerar tanto una
provincia como «LIQUIDO» como localidades, porque solo excluía «LIQUID». Dos
candidatos provocaban dejar la localidad pendiente. Se amplía la exclusión a
LIQUID, LIQUIDO y LIQUIDA y se añade resolución postal con procedencia explícita.

## Decisión

La consulta se hace por país configurado y CP como cadena, conservando ceros
iniciales. Cinco dígitos no determinan el país. Este piloto configura España y
lo indica en pantalla; el resolver se abstiene si el país está ausente o no es
ES. No implementa todavía formatos postales del resto de Europa.

El catálogo distingue localidad, municipio y provincia, admite varias localidades
por CP, nombres bilingües/alias, versión y fuente. El país y la relación postal
proceden del catálogo, no de reconstruir letras o adivinar a partir del prefijo.

Si existe una sola candidata compatible, se proponen localidad y provincia. Un
nombre claramente incompatible produce conflicto. Se toleran diferencias de
mayúsculas, acentos y hasta dos ediciones en nombres de al menos seis caracteres,
solo entre las candidatas del CP. Esa tolerancia es una heurística de revisión,
no prueba de que el texto o la dirección sean correctos.

Para CP compartidos solo un nombre exacto o un identificador de localidad dentro
del recorrido puede reducir la lista a una opción. Si no, queda ambigua. El
resolver admite `routePlaceIds`, pero la pantalla aislada todavía no carga los
recorridos del usuario: ese enlace con la aplicación principal sigue pendiente.
La revisión presenta las candidatas; no registra paquetes ni permite resolver
una ambigüedad como si fuera una identificación automática confirmada.

## Cobertura y fuentes

El catálogo distribuido contiene **una asociación revisada**:

| País | CP | Localidad | Municipio | Provincia |
| --- | --- | --- | --- | --- |
| ES | 31610 | Villava/Atarrabia | Villava/Atarrabia | Navarra |

Alias: Villava y Atarrabia. La sede electrónica municipal publica la asociación
CP/localidad/provincia en su dirección institucional. Comprobación: 2026-10-30.
Fuente: https://sedeelectronica.villava.es/default.aspx
Contraste municipal: https://www.pamplona.es/entidades/ayuntamiento-de-villava-villava-atarrabia

Esto acredita esa relación, **no demuestra que la lista de localidades de ese
CP sea exhaustiva**. `completePostalKeys` permanece vacío. La pantalla indica
«catálogo piloto parcial» y solicita comprobar la propuesta. No se vende esta
referencia como una base postal nacional completa, ni como consulta en vivo a
Correos. Un CP no incluido conserva la lectura OCR y muestra falta de cobertura.

Correos explica que una consulta por CP puede devolver una localidad o varias y
ofrece productos completos de datos postales:
https://www.correos.es/es/es/herramientas/codigos-postales/detalle?query=30383&searchtype=001
https://www.correos.es/es/es/empresas/marketing/identifica-a-tus-clientes-potenciales/base-de-datos-de-codigos-postales

Para ampliar cobertura debe seleccionarse un proveedor/versionado con condiciones
de reutilización apropiadas y revisar relaciones uno-a-varios, entidades de
población y municipios. CartoCiudad documenta direcciones con CP y unidades
administrativas y sus condiciones de atribución; sus distintos servicios y las
asociaciones observadas no equivalen por sí mismos a un catálogo postal exhaustivo:
https://www.cartociudad.es/web/portal/faq

No se contrata ni descarga una base comercial como parte de este cambio.

## Integración y significado de la confirmación

El parser conserva `rawText` sin sustituir «Vittava» por otra palabra. Los campos
de revisión reciben los valores canónicos con `PostalResolution` que conserva
estado, fuente, cobertura, candidatas y versión. La provincia sigue siendo
opcional. No se considera validada la calle ni la existencia real de la entrega.

La sesión sigue exigiendo dos capturas distintas coherentes. Cuando la localidad
es propuesta por CP, la pantalla dice «Calle y CP repetidos · revisa la localidad
propuesta»: dos lecturas no constituyen dos observaciones independientes de la
localidad. La consulta al catálogo nunca suma una observación de cámara.

Una candidata postal completa permite que el modo de texto pequeño deje de
intentar releer la localidad que ahora aporta el catálogo. El CP y la calle
siguen obteniéndose de cada imagen; no se unen fotogramas parciales. Las lecturas
ambiguas, códigos múltiples, calles múltiples o destinos extranjeros explícitos
no se completan mediante este catálogo. La detección textual de país extranjero
es limitada (FRANCE/FRANCIA, PORTUGAL, DEUTSCHLAND/GERMANY/ALEMANIA), no sustituye
la configuración del país ni resuelve todos los envíos internacionales.

La consulta es en memoria y funciona sin red. `REAL_POSTAL` registra únicamente
muestra, estado, número de candidatas y cobertura completa/parcial; no CP, nombres,
direcciones ni texto. La confirmación y el texto se descartan al limpiar la prueba.

## Verificación y ejecución

Las pruebas de lógica cubren la captura patrón, alias, errores menores,
contradicciones, CP compartidos, ámbito de recorrido, país, ceros iniciales,
códigos desconocidos, marcadores de producto, privacidad y dos capturas.
Resultado local: 118 pruebas Dart superadas (18 nuevas postales), análisis
estático sin incidencias y 19 pruebas del instalador superadas.
Se ejecutan con `package:test` sobre el código Dart; no ejecutan ML Kit nativo.
El análisis de pantalla usa Flutter/camera con adaptadores nativos de prueba.
La validación Flutter íntegra y el ensayo de cámara se realizan en el Mac.

El instalador es acumulativo sobre RB-OCR-016, 017 o 018 conocidos. Incluye las
mejoras de texto pequeño y logos. Hace copia previa, comprueba versiones y conserva
código desconocido. `--restore RUTA_COPIA` restaura solo sus archivos.

```bash
cd "$HOME/Developer/riderbiz/apps/mobile"
python3 -u "$HOME/Downloads/riderbiz_ocr_localidad_cp_v1.py" --run
```

Ejecuta formato, análisis y pruebas Flutter de OCR, operadores y código postal
antes de abrir la cámara. `--check` valida sin cámara; `--run-base` usa control
720 sin detalle selectivo, con la misma referencia postal. Los logs se añaden a
`riderbiz_localidad_cp_1080.txt` o `riderbiz_localidad_cp_control_720.txt` en
Escritorio (mobile si no existe). La prueba física debe verificar campos y
procedencia, no solo que desaparezca «Pendiente».
