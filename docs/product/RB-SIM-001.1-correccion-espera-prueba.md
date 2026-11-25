# RB-SIM-001.1 · Preparación de la prueba del simulador

El registro del Mac se detiene en simulation_app_test.dart, al comenzar
simulation banner survives profile navigation and exit restores the real screen.
Las pruebas anteriores del extracto pasan, incluida la integración VROOM/OSRM.

La prueba creaba WorkspaceStore, incluida su Future.value inicial de escrituras,
en FakeAsync y después esperaba reset dentro de tester.runAsync. Esa preparación
queda esperando una microtarea del reloj falso que no avanza mientras runAsync
espera. Se ha reproducido este mecanismo con Dart y fake_async: el caso antiguo
no termina hasta bombear el reloj falso; crear la cola en la misma zona real
completa la preparación sin ese bombeo.

La base y ambos almacenes se construyen ahora dentro de runAsync, junto con la
preparación. Se conserva el escenario, las verificaciones de navegación, franja
persistente, conservación de datos reales y retorno a la cuenta. La preparación
tiene límite explícito y la espera del Dashboard utiliza un número limitado de
frames, sin pumpAndSettle al inicio. No se omite la prueba ni se amplía el límite
global de Flutter. La lógica del simulador y de la cuenta real no cambia.

El validador muestra las fases SIM-TEST y una señal de actividad cada diez segundos
durante las pruebas. El registro completo de eventos se conserva sin mezclarlo
con esas señales. Una espera sigue siendo un error si no cumple los límites.

Análisis Dart de la prueba: sin incidencias. Reproducción de las dos variantes
de cola: comprobada. Integridad, copia previa, restauración y validación del
instalador: comprobadas con Python. La prueba Flutter completa y el dispositivo
se validarán en el Mac; no se afirman como ejecutadas aquí.
