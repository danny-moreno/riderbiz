# RB-SIM-001.4 · Retirar por completo la ruta del simulador

El registro de v15.3 supera la comprobación de la cuenta real visible, pero
encuentra aún la franja de simulación. Una transición de salida puede mostrar
la pantalla de destino mientras mantiene montada la ruta saliente. La espera
anterior terminaba en cuanto aparecía la cuenta real, antes de retirar la ruta.

La condición exige ahora simultáneamente: cuenta real visible y SimulationApp
retirada por completo, incluso buscando elementos fuera de pantalla. Se
conserva el límite de 2 segundos y se exige explícitamente que no quede ningún
SimulationApp. Después siguen las verificaciones de ausencia de la franja,
datos reales intactos y datos ficticios guardados. Se mantienen las correcciones
anteriores de runAsync y la comprobación de apertura del perfil.

No cambia el código funcional de la app ni se elimina u omite ninguna prueba.
El análisis de los archivos de simulación pasa. La reproducción Dart del reloj
y la transición no sustituye las pruebas de widgets. La batería Flutter y el
Samsung siguen pendientes de ejecutar en el Mac antes de confirmar el cambio.
