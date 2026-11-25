# RB-UI-013.3 · Degradados visibles

El usuario confirma RB-UI-013.2 en su Dashboard, pero no percibe los degradados.
La versión abierta es la correcta. El acabado previo es demasiado tenue.

Se refuerza el sistema compartido: superficies claras con aqua al 22 %, aqua al
8 % en la transición y lima al 14 %; superficies oscuras con aqua al 15 %, base
petróleo y extremo sombreado al 40 %. Las paradas son 0 / 0,45 / 1. En bloques
de color se incrementa la diferencia del segundo tono de 18 % a 38 %, siempre
en la dirección que favorece el contraste con su texto. El primer tono de cada
bloque de color sigue siendo su color asignado. Los degradados son estáticos.

El cambio llega mediante los componentes ya integrados a paneles, tarjetas,
ventanas, accesos, botones y recuadros. El GPS conserva opacidad 0,8 y su posición.
Se mantiene la prueba de pintado y se exige una diferencia visible entre las
muestras interiores. Se conserva la corrección de lectura verde/rojo de v14.2.
No cambian datos, reglas de asignación, aceptación de lectura o rutas.

Validación local: análisis Dart de componentes y prueba modificada, 24 relaciones
de texto/superficie con muestras entre paradas y contraste mínimo 4,56:1, además
de comprobaciones Python del instalador. Esto no equivale a ejecutar Flutter ni
a validar visualmente el Samsung. El instalador exige toda la batería Flutter
sin omisiones antes de compilar e instalar. La revisión visual queda pendiente.
