# RB-SIM-001.3 · Espera de salida del simulador

El registro de v15.2 confirma que lectura y sus avisos pasan. El fallo mostrado
está en la comprobación de retorno a la cuenta real. La fixture persistente se
creó en runAsync. Su Future de escritura pertenece al reloj real; avanzar solo
el reloj simulado no garantiza que se solicite el cierre antes de consumir la
transición de 400 ms.

La prueba espera ahora flush() en runAsync con límite de 10 s y después bombea
la navegación con un límite de 2 s. Sigue exigiendo la cuenta real visible,
franja de simulación ausente, datos reales vacíos y datos ficticios conservados.
Además exige que se abra el campo de nombre del perfil antes de salir.
No se altera la app ni se omiten pruebas. No se aumenta el timeout global.

Una reproducción Dart con fake_async confirma que el reloj simulado por sí solo
no completa la continuación de la cola real, y que esperar primero esa cola
permite finalizar después el reloj de la transición. Es una reproducción del
mecanismo asíncrono; no equivale a ejecutar el widget Flutter.

El análisis de las pruebas de simulación pasa. La batería Flutter completa y
la actualización del Samsung se ejecutarán en el Mac y siguen pendientes.
