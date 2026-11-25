# RB-OCR-011 · Evidencia en video y disposicion de lineas

## Evidencias revisadas el 2026-10-27

- Screen_Recording_20261027_190016.mp4: duracion aproximada de 25 segundos;
  primera confirmacion cerca del segundo 21. El usuario confirma que muestra
  la version anterior al consenso de campos. Aparecen avisos de destinatario,
  codigo postal y formato. Tras confirmar se observa de nuevo un aviso rojo,
  mientras el contador conserva la lectura. Este comportamiento visual queda
  pendiente de correccion.
- Segunda grabacion, aportada como «grabacion 2»: duracion aproximada de 20
  segundos; primera confirmacion cerca del segundo 17. El video no acredita
  por si solo las opciones de compilacion activas. Muestra avisos de formato
  y destinatario pendiente, con cambios de encuadre durante la prueba.

Los tiempos se cuentan desde el inicio de cada grabacion e incluyen encuadre y,
en el primer caso, arranque de camara. No equivalen a latencia del motor ni a una
comparacion controlada. No se afirma una mejora porcentual entre los videos.
Las imagenes son grabaciones de la vista previa, no los buffers nativos que se
enviaron al reconocedor. No permiten reconstruir con certeza el texto OCR que
provoco cada aviso, que ademas puede permanecer visible brevemente.

## Fragilidades verificadas en el codigo

El aviso sintetico admitia un guion con espacios a ambos lados o la ausencia
del guion, pero rechazaba separaciones como PRUEBA-SIN y PRUEBA -SIN. Se permiten
las variantes de espacios alrededor del guion manteniendo todas las palabras
del marcador, su normalizacion existente y la comprobacion de unicidad.

La muestra situa la fecha en una columna y el destinatario en otra, casi a la
misma altura. El patron de destinatario exigia que la linea contuviera solo el
nombre sintetico. Se permite el prefijo de fecha dd/mm/aaaa seguido de espacio
en esa misma linea. El valor extraido sigue siendo solo PERSONA SINTETICA ...;
la fecha no aporta ni corrige datos del destinatario.

Son dos variaciones estructurales comprobables del parser. Los videos sugieren
investigarlas, pero no demuestran que sean la causa de cada rechazo observado.
No se sustituyen digitos ni letras, no se deducen referencias o direcciones y
no se usa el codigo de clasificacion como codigo postal. Se mantienen los
controles de datos repetidos, etiquetas multiples y marcador obligatorio.

El diagnostico recipient_lines se ajusta al mismo prefijo de fecha para no
informar cero cuando esa variante se reconoce. OCR_OPTIONS informa al abrir
la camara si OCR_TEMPORAL_FIELDS esta habilitado, solo con OCR_DIAGNOSTICS=true.

## Verificacion pendiente

Se incorporan nueve pruebas de variantes y rechazos. Ejecutar analisis y suite
OCR con el consenso desactivado y activado. Comparar con las mismas muestras
impresas, luz y movimiento, registrando OCR_OPTIONS y OCR_FIELD_CONFIRMATION
cuando aparezca. La aceptacion fisica sigue pendiente. No se modifica la
resolucion, el enfoque, la iluminacion ni el diseno de captura.
