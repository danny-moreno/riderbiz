# RB-UI-032 · Gastos y distribución de la furgoneta

Fecha: 13/11/2026. Base: Equipo v31.4 validado en Samsung.

## Gastos

Categorías con texto centrado y completo en una línea. Tres columnas cuando el ancho y el tamaño del texto lo permiten; opciones de ancho completo con texto ampliado, sin reducir el tamaño de accesibilidad ni cortar palabras.

Guardar gasto va dentro del formulario, inmediatamente después de Observaciones. No reserva una banda fija ni superpone contenido; se puede desplazar hasta el botón también con el teclado abierto. Se mantienen importe en céntimos, fecha, justificante, prevención de doble guardado, persistencia y reintento.

## Furgoneta

Accesos Plano / Zona / Vehículo. El selector horizontal de zonas y las herramientas mantienen cada etiqueta en una sola línea. Zona contiene Datos / Posición y tamaño / Color y áreas para evitar un formulario continuo muy largo. Los ajustes permanecen en un único borrador entre pestañas.

Ampliar plano abre una superficie que cubre la navegación inferior. Prioriza el suelo útil de carga y conserva las proporciones del modelo seleccionado. Permite seleccionar zonas, mover, dibujar y redimensionar. Editar datos de la zona regresa a su pestaña. Volver conserva el borrador sin persistirlo.

Guardar distribución y Cancelar edición pasan al contenido desplazable. La persistencia continúa siendo explícita y conjunta para modelo y zonas. Se conservan validaciones de geometría, etiquetas únicas, capacidad positiva, asignación de áreas y restauración tras fallo de escritura.

## Verificación

Comprobaciones locales: sintaxis Dart con parser, integridad del paquete y huellas de las fuentes; actualización desde v31.4, repetición, restauración y rechazo de cambios desconocidos. Revisión geométrica de la ampliación para los cuatro modelos.

Pruebas Flutter actualizadas para el guardado desplazable, teclado, tamaños de texto y nuevos accesos. Incluye regresiones de etiquetas sin corte y borrador compartido con la ampliación. El lanzador exige análisis y pruebas completas antes de compilar/instalar en Samsung.

Pendiente en esta entrega: ejecutar Flutter en el Mac y revisar visualmente ambas pantallas en el Samsung. No se dispone de Flutter ni del dispositivo físico en el entorno de preparación.
