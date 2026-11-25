# RB-UI-033 · Gastos y personalización de la furgoneta

Fecha: 13/11/2026. Implementa las propuestas visuales aprobadas en esta conversación.

## Gastos

Tres categorías con nombres completos centrados en una línea. La disposición se adapta al texto ampliado y a pantallas estrechas sin cortar palabras. Guardar gasto forma parte del bloque Observaciones al final del formulario, con margen inferior compacto. Se reserva el área táctil accesible de Minimizar; no hay pie fijo de guardado, banda de maqueta ni texto de propuesta visual en la app.

Se mantienen importe en céntimos, fechas, escaneo/importación/verificación de justificantes, escritura explícita, bloqueo de doble guardado y reintento.

## Dos pantallas conectadas

Personalizar zona: identificación, nombre, medidas reales opcionales (ancho/fondo/alto en cm; admite coma decimal), máximo de paquetes, colores predefinidos en una fila, Personalizar color, Agregar zona, áreas de reparto, información, Guardar distribución y Cancelar edición. Información de distribución recomienda comenzar con 20 paquetes por zona y ajustar el máximo a los paquetes y al contenedor real. Se eliminan de ese desplegable las flechas y los porcentajes del dibujo; mover y redimensionar se gestiona en Personalizar espacio.

Personalizar espacio: cabecera compacta con el logotipo oficial, modelo de referencia, selector de zonas, Mover y Cambiar tamaño, gran plano y columna de colores a su izquierda. La barra incluye Personalizar color. Acceso inferior claro a Personalizar zona, sin iconos superiores ambiguos ni botón de guardado que tape el mapa. En ventanas pequeñas o con texto ampliado los controles siguen accesibles mediante desplazamiento.

Las dos pantallas editan un mismo borrador. Volver desde Espacio no guarda ni cancela. Guardar distribución persiste modelo y zonas juntos; cancelar descarta el borrador.

v33.3: los dos selectores de herramienta usan texto e icono oscuros sobre lima al seleccionar y el color de texto de la superficie al deseleccionar, en claro y oscuro. Bajo el selector del modelo aparece un aviso compacto: el modelo es orientativo para distribuir las zonas y hay que comprobar las medidas reales de la furgoneta. La recomendación de 20 paquetes no sobrescribe el máximo personalizado guardado.

## Colores y contenedores

Selector personalizado local con canales RGB y código HEX. Cancelar conserva el color anterior. Se utiliza color opaco y se valida el HEX antes de aplicarlo.

Las medidas reales son metadatos propios de cada contenedor y no se calculan ni cambian al mover/redimensionar el dibujo o seleccionar otro modelo. Las dimensiones introducidas deben ser positivas y finitas; la capacidad debe ser un entero positivo. Las zonas sin dimensiones siguen siendo válidas. Se conserva la clave existente target para la capacidad, evitando romper los datos guardados.

## Estilo para todos los modelos

Una ilustración nativa y escalable compartida representa carrocería plateada, parabrisas, cabina, asientos, espejos, suelo oscuro, pasillo, puertas traseras, zonas de colores y tiradores de selección. Se aplica a todos los modelos disponibles sin reemplazar registros de usuario ni guardar imágenes ficticias por modelo.

Catálogo de referencia disponible: Ford Transit Custom L1H1 y L2H1, Renault Trafic L1H1 y L2H1. Cada modelo conserva sus dimensiones de referencia. El mismo cálculo proporcional se usa para pintar y para interpretar los gestos. También se conserva un modelo adicional ya guardado cuando tiene identidad y medidas válidas, en vez de sustituirlo por el modelo por defecto.

La silueta es una representación orientativa con estilo común, no una reproducción homologada de la carrocería exacta de cada fabricante. La distribución no calcula ocupación volumétrica ni impone físicamente el límite de paquetes durante el reparto.

## Verificación y límites

Sintaxis Dart/Python, integridad SHA-256, huellas de fuentes, alcance, actualización desde v31.4/v32, repetición, restauración y rechazo de cambios locales desconocidos comprobados en el entorno de preparación. Se comprueba la geometría proporcional para los cuatro modelos y varias orientaciones.

Las pruebas Flutter incluyen las dos pantallas en claro/oscuro, cambios de modelo, mover/redimensionar, medidas y capacidad, colores personalizados/cancelación, escritura conjunta, conservación del borrador, fallo de persistencia y reapertura. La validación inicial incluye estas pruebas y luego se exige la suite completa sin omisiones.

Pendiente de ejecutar en el Mac: flutter analyze, pruebas Flutter, compilación Android y revisión física del Samsung. En este entorno no hay SDK Flutter ni conexión al dispositivo. El instalador conserva la app previa hasta superar las validaciones obligatorias e instalar de forma comprobada.
