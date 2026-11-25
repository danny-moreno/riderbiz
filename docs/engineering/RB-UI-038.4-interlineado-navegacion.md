# RB-UI-038.4 — Interlineado de navegación con texto ampliado

La validación de v38.3 superó seis de las ocho regresiones. En 320 × 568,
con TextScaler.linear(2.0), ambos temas midieron una barra de 208 dp frente
al límite estricto de 198,8 dp. Las pruebas posteriores no llegaron a ejecutarse.

La navegación conserva cinco columnas. Las etiquetas no tenían un interlineado
explícito y al envolver el texto ampliado acumulaban una altura excesiva.
Se establece height: 1.2 exclusivamente en el estilo de esas etiquetas.
Se conserva el tamaño de fuente, TextScaler del sistema, ajuste a varias líneas,
texto completo, colores, selección, acciones y botón Minimizar de 48 × 48 dp.
No se introduce recorte, elipsis ni un límite de escala o de altura de la barra.

Las ocho regresiones originales permanecen idénticas, incluido el límite del
35 % para la barra y del 65 % para el cuerpo. Se conserva la corrección de
Overlay y el diagnóstico original de v38.3. El instalador reconoce la fuente
v38.3 por SHA-256, realiza copia previa y mantiene los controles de conflictos.

Validación en este entorno: integridad del paquete, sintaxis Python,
instalación sobre una base sintética v38.3, repetición sin cambios,
restauración de copia y rechazo de contenido desconocido antes de escribir.
No hay SDK Flutter ni dispositivo Android en este entorno. No se afirma que
las ocho regresiones ni la suite completa hayan pasado. Deben ejecutarse en
el Mac antes de instalar la app; el validador conserva ese orden obligatorio.
