# RB-SIM-001.2 · Expectativas del saludo y la confirmación

El registro de v15.1 muestra que la preparación termina y se abre el simulador.
Los dos fallos restantes corresponden a textos que las pruebas esperaban mal:
el Dashboard muestra «Hola, Alex · Repartidor de prueba.» y el aviso estándar
del lector muestra «LEÍDO» en mayúsculas. Las pruebas buscaban solo el nombre y
«Leído» con otra capitalización, respectivamente.

Se exige el saludo completo dentro del bloque approved-profile y se comprueba
también el nombre guardado. En lectura se verifica el título exacto «LEÍDO»,
la referencia, la zona A1, el contador de identificadores y el degradado verde.
Se mantiene el título exacto del duplicado y se comprueba su degradado rojo,
contador sin duplicados, número de paquetes y acción de finalizar.

La interfaz y la lógica del simulador permanecen idénticas a v15.1. Se conserva
la corrección de la preparación FakeAsync/runAsync y el progreso del validador.
No se omiten pruebas ni se sustituyen sus verificaciones por búsquedas genéricas.

El análisis Dart de los tres archivos de pruebas de simulación pasa. Las pruebas
Python de instalación y restauración y las 29 comprobaciones del escenario
empaquetado pasan. La batería Flutter completa y la comprobación del Samsung
seguirán ejecutándose en el Mac antes de confirmar la actualización física.
