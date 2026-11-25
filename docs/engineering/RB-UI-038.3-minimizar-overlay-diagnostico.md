# RB-UI-038.3 — Minimizar fuera del navegador y diagnóstico original

El marco se coloca en MaterialApp.builder, por encima del navegador. Su control
transitorio/independiente de Minimizar incluía Tooltip sin disponer de Overlay.
Es un defecto comprobable en esa estructura de widgets; el fragmento recibido
no contiene las dos excepciones originales y no permite confirmar que sean los
únicos problemas de ejecución.

El control conserva el botón, área táctil, colores, semántica y acción nativa.
La ayuda Tooltip se añade solo cuando Overlay.maybeOf(context) encuentra la
capa necesaria. La barra dentro del navegador mantiene la ayuda visual y la
corrección de altura de v38.2 permanece intacta.

Las ocho regresiones de altura no se modifican ni se eliminan. Siguen comprobando
la ausencia de excepciones, visibilidad, espacio del cuerpo y objetivo táctil.

El validador conserva la primera excepción de cada prueba en vez de sustituirla
por excepciones posteriores agregadas. El motivo final de detención incorpora
esa causa inicial; el registro completo sigue guardando todos los mensajes.

Se han comprobado aquí sintaxis e integridad del paquete, operaciones de instalación
y el tratamiento de diagnósticos sintéticos. Flutter y el Samsung deben validarse
en el Mac. No se declaran aprobadas las ocho regresiones ni los 41 casos anteriores.
