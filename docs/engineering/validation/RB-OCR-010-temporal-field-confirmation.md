# RB-OCR-010 · Confirmacion temporal de campos sinteticos

## Estado y condiciones

PREPARADO el 2026-10-27. El usuario comunica una espera de 8 a 15 segundos para
una lectura correcta en papel, con luz media y movimiento habitual de la mano,
y la necesidad de buscar el encuadre. Esta prueba no cumple el ritmo deseado.
Las lecturas previas en pantalla tardaron aproximadamente 4 a 6 segundos.
Son estimaciones manuales; no son percentiles ni un benchmark normalizado.

Las condiciones operativas exigidas son etiquetas impresas, movimiento de mano
e iluminacion variable, incluida poca luz. No se valida solo en condiciones de
inmovilidad e iluminacion favorable. La iluminacion auxiliar automatica sigue
sin estar implementada.

La fotografia aportada muestra una confirmacion SYN-000003 y todos los datos
obligatorios dentro de la vista previa. El aviso de prueba es menor que la
referencia y el destino. Es una fotografia de la pantalla, no el fotograma
original recibido por ML Kit: no acredita su nitidez ni permite atribuir toda
la demora al aviso, al enfoque o a la validacion temporal.

## Cambio experimental

OCR_TEMPORAL_FIELDS=true permite confirmar a partir de observaciones parciales
coherentes de un unico paquete, sin exigir dos fotogramas completos. Por defecto
la opcion esta desactivada y se mantiene la confirmacion anterior.

- Cada observacion debe pasar el parser sintetico existente y contener la
  referencia SYN y un operador identificado. No se elimina ni se relaja el
  marcador sintetico. Sin texto util o sin marcador este cambio no ayuda.
- Cada campo obligatorio requiere dos observaciones coincidentes, dentro de
  una ventana maxima de dos segundos iniciada en la primera observacion elegible.
- Una unidad opcional, una vez observada, tambien requiere dos observaciones;
  no se descarta simplemente porque otros fotogramas no la muestran.
- Una contradiccion, otra referencia u otro operador reinicia todos los votos.
  Los campos repetidos o ambiguos y los valores invalidos no aportan votos.
- Caducidad, cambio de rotacion y limpieza de la sesion eliminan los votos.
- Se mantienen la prevencion de duplicados, la siguiente lectura inmediata,
  las animaciones y las comprobaciones de cancelacion y ciclo de vida.

Se conserva en memoria un candidato breve con valores ya parseados, no imagenes
ni texto OCR completo. El uso de parciales supone un cambio de politica frente
a la exigencia anterior de fotogramas completos. Se comprueba cada campo dos
veces, pero eso no equivale a haber leido toda la etiqueta en una sola imagen.
La correspondencia entre paquete y texto depende de que el parser rechace las
referencias o campos repetidos; no acredita separacion geometrica de etiquetas.

Con OCR_DIAGNOSTICS=true, OCR_FIELD_CONFIRMATION registra observaciones y tiempo
desde la primera observacion elegible hasta la confirmacion, sin valores de los
campos. No mide el tiempo desde que aparece fisicamente la etiqueta. No se anaden
archivos de datos ni transmisiones externas.

## Validacion pendiente

Se preparan diez pruebas de consenso y dos pruebas de integracion de sesion.
Ejecutar analisis y suite OCR con la opcion desactivada y activada. Comprobar
fisicamente las mismas dos muestras impresas y comparar tiempo, movimiento,
fallos y duplicados. No se promete una latencia ni una precision antes de medir.
No se modifica la captura, el enfoque, la luz, los parsers ni la integracion iOS.
