# RB-OCR-012 · Cadencia, consenso móvil y transición entre paquetes

Estado: preparado; requiere análisis, pruebas Flutter y medición en Android.

## Evidencia

Grabación Screen_Recording_20261027_194628(1).mp4, 14,37 s. SYN-000004
se confirma cerca de 4,8 s; ya estaba visible al comenzar la grabación, por
lo que no conocemos la latencia anterior al inicio. SYN-000003 queda
suficientemente encuadrada hacia 8,8–9,0 s y se confirma cerca de 11,8 s.
El contador llega a 2. Durante el cambio aparece un aviso rojo de formato.
Son dos observaciones con ajustes de encuadre; no son un benchmark.

## Cambio

OCR_FAST_CAPTURE=true reduce el intervalo mínimo entre envíos directos de
350 a 150 ms. Se mantiene una sola lectura en curso; los fotogramas recibidos
mientras el reconocedor está ocupado se descartan antes de copiar el buffer.
No hay cola ni se cambia la resolución, el enfoque o la exposición. Puede
aumentar el consumo y la temperatura; medir sesiones continuas en el teléfono.
El camino con selección de fotogramas conserva su intervalo anterior.

Con OCR_TEMPORAL_FIELDS=true y OCR_FAST_CAPTURE=true, el consenso usa una
ventana móvil: ambos votos de cada campo deben tener como máximo 2000 ms.
Los votos antiguos se descartan aunque sigan llegando otros campos. Un vacío
no vota. La falta de observaciones elegibles durante más de dos segundos,
un retroceso del reloj, un cambio de orientación o una contradicción reinician
el candidato. Cada observación sigue exigiendo marcador sintético, referencia
y operador válidos. Los datos repetidos o ambiguos invalidan el candidato.
Una unidad observada se exige dos veces y no desaparece al caducar sus votos.
No se mezclan referencias ni se inventan, completan o corrigen valores.

Sin OCR_FAST_CAPTURE, se conserva la ventana fija anterior para comparar.
OCR_OPTIONS incluye fast_capture y direct_interval_ms. OCR_FIELD_CONFIRMATION
añade rolling_window: eligible_elapsed_ms sigue contando desde la primera
observación apta del candidato, no desde que el papel entra en escena; ahora
puede superar dos segundos aunque todos los votos usados sean recientes.

La interfaz muestra BUSCANDO ETIQUETA de forma neutral cuando no hay una
confirmación activa. Los avisos de campos pendientes o formato se mantienen
en ese estado, sin un cartel rojo por cada intento. Los errores de cámara
conservan el aviso rojo y la acción de reintento. La confirmación verde, la
zona animada, la duración de dos segundos y el contador se conservan.
No se bloquea la siguiente etiqueta durante la animación.

## Verificación

Comprobaciones locales: sintaxis y formato con Dart 3.13.7; 52 aserciones
superadas ejecutando las fuentes nuevas de consenso y cadencia con tipos de
borrador y operador aislados. Esto no ejercita el parser real, Flutter, la
interfaz ni el dispositivo. También se verifica la instalación sobre archivos
formateados, el alcance de archivos, copias, repetición y restauración exacta.

Se añaden pruebas de ventana móvil frente a fija, votos caducados, cambios de
identidad, contradicciones, unidad opcional, reloj, orientación, descarte de
buffers ocupados, resultado tardío tras clear y transición visual.
El instalador valida todos los archivos antes de escribir, crea una copia
previa y permite --restore RUTA para restaurar solo sus archivos si no han
cambiado desde la instalación. Rechaza sobrescribir modificaciones posteriores.

Ejecutar la suite OCR con las opciones anteriores y con OCR_FAST_CAPTURE=true.
Comparar series de diez etiquetas impresas distintas con luz media, movimiento
normal y la cámara abierta: registrar tiempo completo hasta LEÍDO, aciertos,
contadores, fallos y calentamiento. Después repetir con poca luz. Objetivo
propuesto: 1–2 s por etiqueta; no es un resultado acreditado por este cambio.

Referencia: https://developers.google.com/ml-kit/vision/text-recognition/v2/android
Google recomienda descartar nuevos fotogramas mientras el detector procesa.
