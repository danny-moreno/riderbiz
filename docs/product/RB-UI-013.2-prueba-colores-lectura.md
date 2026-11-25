# RB-UI-013.2 · Comprobación de colores de lectura con degradado

La ejecución del Mac informa de un fallo en reading_gps_refinement_test.dart:
la prueba consultaba BoxDecoration.color, cuyo valor es null cuando el fondo se
pinta mediante gradient. El aviso ya conserva su verde o rojo como primer tono.

Se corrigen ambas expectativas para exigir un LinearGradient, el tono semántico
exacto (verde de lectura o rojo de repetición), un segundo tono distinto,
opacidad completa y contraste mínimo de 4,5:1 con el texto en ambos extremos.
Se mantienen las comprobaciones de silencio inicial, textos de confirmación y
ausencia de la invitación a seguir leyendo cuando el paquete está repetido.
No se elimina ni omite la prueba, ni se modifica el componente de lectura.

Análisis local: el bloque corregido y su aplicación de prueba se extraen sin
reescritura a un archivo temporal de análisis, sin las dependencias GPS ausentes
en este entorno. Dart analyze pasa para ese bloque y el componente de lectura.
Esto no equivale a ejecutar la prueba Flutter completa. La ejecución de widgets
y la comprobación en el dispositivo siguen pendientes del Mac, y el instalador
mantiene la exigencia de superar toda la batería sin omisiones antes de instalar.

La corrección de tarjetas y ventanas de v14.1 se conserva. Las únicas diferencias
respecto a v14.1 son esta prueba, la identificación de revisión, documentación y
los metadatos del instalador. No se alteran datos ni reglas de funcionamiento.
