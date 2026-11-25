# RB-REPARTO-026 · Pendientes y voz de RiderBiz

Diseño aprobado en conversación el 10 de noviembre de 2026.

- Minimizar conserva la burbuja Android y su arrastre. La acción ocupa un arco bajo de unos 26 dp en texto normal, con la etiqueta centrada dentro del área pintada. El área táctil sigue siendo de al menos 48 dp. El arco crece solo cuando el tamaño de texto lo necesita; el cálculo comprueba las esquinas de la etiqueta, no solo su línea base.
- La revisión de cierre muestra dirección, identificador abreviado y zona. El identificador completo sigue disponible para accesibilidad y pulsación prolongada. Entregado/Recogido e Intentar otro día son decisiones iguales lado a lado; con texto ampliado se apilan. Volver al reparto tiene su propio botón de ancho completo, separado.
- Entregado/Recogido usa verde semántico con check, nunca Volt. La devolución al operador usa ámbar e icono de retorno. Se mantiene la indicación de que no se programa una fecha.
- Intentar más tarde utiliza una tarjeta con degradado sutil derivado de las superficies del tema y Aqua, zona visible y estado ámbar. Reintentar es el CTA Volt. Revisar para cerrar jornada y Cerrar permanecen fijos al pie de la ventana; también hay un cierre superior inmediato.
- Los textos se adaptan a claro y oscuro usando los tokens ya centralizados. No se añaden HEX en widgets. El foco continúa visible en las acciones.
- RiderBiz habla en primera persona y trata de tú al conductor: «Estoy optimizando tu ruta». En la primera preparación, el encabezado es «¿Listo para ganar dinero hoy?». Al recalcular se mantiene la información de optimización sin repetir la bienvenida. Se conserva la animación existente, el movimiento reducido, el tiempo de cálculo y la entrada directa en Reparto; no se añaden pantallas ni esperas.

## Comportamiento conservado

No cambian el almacén, las tarifas, el motor de ruta, los estados contables ni el código Android. No entregado/no recogido sigue pasando a Intentar más tarde. Solo un guardado correcto retira un paquete de la lista; un fallo mantiene la ventana y permite reintentar. Intentar otro día devuelve la tarea al operador, cuenta como no efectuada y no crea una fecha ni ingresos. Se conservan las cinco pestañas, el acceso de pendientes a la izquierda de los tres puntos y la corrección de solapamiento.

## Verificación

Se amplían las pruebas de interfaz para las decisiones de cierre y tarjetas de reintento en 320/390 dp, ambos temas y texto 1×/2×: distribución, áreas táctiles, identificación completa, fallo de escritura, bloqueo mientras guarda y acción elegida. La prueba del arco exige centrado vertical y horizontal y esquinas del texto dentro de la forma. Se actualizan las expectativas de texto de la transición y se comprueba que el recálculo no repite la bienvenida. Las pruebas del almacén y del flujo completo se conservan.

Las comprobaciones ejecutables en este entorno son sintaxis, integridad, geometría del arco y actualización del instalador. El analizador y las pruebas Flutter se ejecutan en el Mac; el instalador se detiene si fallan y solo instala en el Samsung tras superarlas. La entrega del paquete no confirma por sí misma la instalación física.

## Corrección v26.1 · 11 de noviembre de 2026

Las capturas del dispositivo muestran dos defectos: el arco ocupaba aproximadamente la mitad del ancho de la pantalla y saltaba debajo de la navegación al abrir el diálogo de cierre. El ancho procedía de multiplicar excesivamente el ancho de la etiqueta; el salto ocurría porque isCurrent se hacía falso al abrir cualquier ventana, aunque la barra de navegación siguiera visible.

El ancho normal queda fijado en 144 dp y solo se amplía con el texto del dispositivo. Se mantiene el arco bajo, la etiqueta centrada y el objetivo táctil mínimo de 48 dp. Las pruebas cargan Poppins, la tipografía de producción, y verifican el tamaño y la contención de la etiqueta.

El anclaje sigue el estado de visibilidad que transmite el Overlay mediante TickerMode.valuesOf(context).enabled. Diálogos, hojas y menús no desactivan la barra que queda detrás; una página opaca que la cubre sí permite trasladar la acción al pie independiente. El botón y la navegación deben conservar el mismo elemento y rectángulo al abrir y cerrar ventanas. La barrera modal sigue bloqueando las acciones del fondo.

Se añaden ocho casos de regresión para 320/390 dp, claro/oscuro y texto normal/ampliado: apertura y cierre de diálogo, hoja y menú, permanencia de un único botón en el anclaje, posición estable, bloqueo de pulsación detrás del diálogo y recuperación de la acción nativa al cerrarlo. Se conserva la prueba de navegación a una pantalla completa sin barra y retorno. El resto de v26 permanece idéntico.

También se corrige la franja oscura detrás del arco en Reparto. El Scaffold permite extender el fondo y RiderBizBubbleBackdrop lo lleva hasta el borde de la fila opaca de accesos, dejando transparente la fila del arco. La altura reservada se obtiene del mismo cálculo usado por el botón. La ventana de paquetes recibe ese espacio como área segura inferior y el panel de cierre lo respeta: el mapa se ve a los lados del arco, sin ocultar las acciones ni la información. Las otras secciones conservan su distribución. La prueba comprueba que el fondo de pantalla llega al inicio de la fila de navegación.
