# RB-OCR-018 — Texto pequeño en etiquetas reales

Fecha: 2026-10-30. Estado: implementación experimental preparada; pendiente de
análisis/pruebas Flutter del proyecto completo y validación física en SM-G973F.

## Problema y decisión

La etiqueta Amazon aportada usa letra más pequeña en la localidad y el código
postal. El vídeo de RB-OCR-016 muestra una lectura parcial y errores de caracteres;
un tiempo de 244 ms corresponde a una imagen, no a completar correctamente el
paquete. No se utiliza esa cifra como prueba de precisión o de tiempo total.

ML Kit recomienda suficientes píxeles por carácter (idealmente 16 × 16), enfoque
correcto e imágenes acotadas para equilibrar calidad y latencia. Fuente primaria:
[guía oficial Android](https://developers.google.com/ml-kit/vision/text-recognition/v2/android#input-image-guidelines).
Ampliar una imagen pequeña no recupera trazos perdidos. Se conserva detalle de
captura para las lecturas difíciles; no se emplea reconstrucción generativa.

`--run` solicita captura nativa 1080 mediante `ResolutionPreset.veryHigh`.
La resolución efectiva depende de la cámara y debe comprobarse en
`REAL_OCR_CAPTURE_INPUT`. Una captura 1920 × 1080 conserva 1,5 veces más píxeles
por dimensión que 1280 × 720, a igual encuadre. Esto no garantiza un reconocimiento
correcto y aumenta el coste de captura y transferencia.

## Lectura selectiva

La primera lectura usa la etiqueta completa, limitada a un lado largo de 1280 px.
Se hace una sola llamada nativa OCR por imagen capturada. Después de dos vistas
generales, si no hay dirección completa, la siguiente captura puede usar detalle:

1. Banda superior del 72 % de la imagen en posición de lectura.
2. Banda inferior del 72 % (solape del 44 % con la anterior).
3. Imagen completa a resolución de captura.

Las bandas son una heurística general, no una detección aprendida de la posición
de la localidad ni una plantilla específica Amazon. El ancho se conserva íntegro.
Se aplica la rotación 0/90/180/270 correctamente antes de decidir qué región de
la imagen corresponde a la parte superior o inferior. El recorte NV21 conserva
pares VU y bordes pares; no amplía ni interpola la letra de las vistas de detalle.

Los intentos de recuperación fallidos se separan al menos 1200 ms entre inicios
del lector y requieren dos vistas generales intermedias. Si un detalle produce
una dirección completa, se mantiene esa vista sobre capturas nuevas para confirmar
y facilitar revisión. Una imagen vacía, sin calle o con direcciones contradictorias
solicita detalle completo, sin recortar el contexto de esa recuperación.

No se reutiliza una foto para contar dos observaciones, no se unen datos de
fotogramas diferentes y no se completa una dirección inventando letras. Las
confirmaciones siguen exigiendo dos lecturas completas coherentes. Cada vista
puede omitir parte de otra dirección o bloque de la etiqueta: es un piloto con
revisión manual, no una selección automática de destinatario ni un registro de
paquetes. Una contradicción que el recorte no alcance a ver sigue siendo una
limitación a evaluar con remitentes/destinatarios en campo.

La corrección de luminancia original/local se aplica sobre la entrada OCR ya
seleccionada, fuera del isolate de interfaz. No se procesa dos veces el fotograma
para el OCR. El detector de logotipos conserva la imagen completa, con su propia
miniatura; la identificación multimodal de RB-OCR-017 permanece incluida.
Si falla la preparación, se intenta la imagen original y se registra `fallback`.
Si una cámara entrega más de 1920 px de lado largo, se rechaza el detalle preparado
para respetar el presupuesto; el fallback original puede tener mayor coste.

## Localidad y provincia

Se cambia «Localidad / provincia» por «Localidad · candidata». La provincia nunca
se añade como campo obligatorio del parser ni de la confirmación. Si OCR devuelve
ambas en una misma línea se conserva esa línea como candidata; no se separan
mediante suposiciones. En esta prueba aislada aún no está conectado el catálogo
de localidades de los recorridos del usuario. Resolver una localidad mediante
zona/CP requiere una coincidencia inequívoca y detectar conflictos; este cambio
no introduce datos ficticios ni supone que esa integración ya existe.

La pantalla diferencia búsqueda vacía de lectura parcial para que los datos ya
detectados no parezcan una ausencia total de lectura.

## Tiempos y privacidad

`REAL_SMALL_TEXT_INPUT` informa vista, dimensiones, giro, realce, fallback y
tiempo de preparación. `REAL_SMALL_TEXT_TIMING` distingue preparación, llamada
nativa y total de la rama textual. `REAL_OCR_PROBE` mantiene tiempo de sesión
incluyendo la espera de texto y logo; `REAL_OCR_PIPELINE` incluye la canalización.
El valor histórico `native_ms` de `REAL_OPERATOR` y el snapshot ahora incluyen la
preparación de la rama textual; para comparar OCR nativo se usa exclusivamente
`REAL_SMALL_TEXT_TIMING.native_ms`. La pantalla lo indica como «Preparación + OCR».

Los registros no incluyen texto, direcciones, identificadores de paquetes ni
imágenes. Los buffers temporales controlados por la preparación se limpian al
terminar y el resultado solo se conserva en memoria para revisión. No se envían
imágenes a servicios externos ni se modifica el catálogo visual en Drive.

## Validación y límites

Las pruebas locales Dart verifican política de selección y enfriamiento,
conservación de detalle, rotaciones, píxeles Y y pares VU de los recortes,
equivalencia del isolate, límites y no modificación de la entrada. Se ejecutan
también las regresiones previas de calidad, captura real e identificación visual.
Resultado local: 100 pruebas Dart superadas (20 nuevas de texto pequeño),
análisis estático sin incidencias y 16 pruebas del instalador superadas,
incluyendo instalación/restauración desde RB-OCR-016 y RB-OCR-017.
El análisis estático de la pantalla usa Flutter/camera con adaptadores nativos de
prueba. Las pruebas de lógica sustituyen la importación de `flutter_test` por
`test`; no ejecutan el motor ML Kit nativo. No acreditan una mejora de precisión
ni de velocidad en el teléfono.

La comparación debe medir lecturas correctas y tiempo hasta repetir dirección,
no solo tiempo por imagen. Verificar localidad/CP contra la etiqueta, estabilidad
del logo, dirección, enfoque, sombras, arrugas, remitentes múltiples y falsos
positivos. No se promete que todas las etiquetas pequeñas sean legibles.
El ajuste del destello de exposición inicial de la linterna sigue pendiente.

## Instalación y ejecución

El instalador acumulativo admite RB-OCR-016 o RB-OCR-017 conocidos. Incluye el
detector visual si aún no se había aplicado. Conserva cambios ajenos: si detecta
una versión desconocida, se detiene antes de escribir. Crea copia previa y
restauración de sus propios archivos. No modifica el lector sintético.

```bash
cd "$HOME/Developer/riderbiz/apps/mobile"
python3 -u "$HOME/Downloads/riderbiz_ocr_texto_pequeno_v1.py" --run
```

Antes de abrir cámara ejecuta formato, análisis Flutter y pruebas de OCR e
identificación del proyecto. `--check` instala y comprueba sin abrir cámara.
`--run-base` conserva el control nativo 720 sin la selección de detalle, con
logos y luz automática activos. No confundirlo con un control 1080: compara
ambas estrategias completas, no aísla cada componente de la optimización.

Los registros se añaden en Escritorio (o mobile si no existe):
`riderbiz_texto_pequeno_1080.txt` y `riderbiz_texto_pequeno_control_720.txt`.
Enfocar etiqueta completa, mantenerla estable y revisar dirección, CP, localidad
y marca. Compartir el registro permite evaluar la siguiente decisión con datos
del Samsung; no es necesario almacenar texto privado de las etiquetas.
