# RB-UI-LIGHT-001 · Iluminación en icono circular

Estado: cambio preparado para aplicar; requiere verificación en el Mac y Samsung.
Solicitud: reducir el control de luz a un icono circular con opciones al pulsar;
iluminación automática disponible y seleccionada por defecto.

El control pasa de texto visible y flecha a un botón circular de 48 × 48
puntos lógicos, con icono de 24. Mantiene un área cómoda para pulsación y
descripción accesible/tooltip del modo y estado. Se conservan los colores
de RiderBiz: Midnight, Aqua y Volt.

Pulsar despliega Automática, Encendida y Apagada; la opción seleccionada
queda marcada. Se conserva Automática en el menú para volver a ella después
de una selección manual. No aparece un selector adicional en la cámara.

OCR_AUTO_LIGHT pasa a true por defecto, sin exigir la opción de compilación.
Cada apertura de cámara —incluidos reintento y reanudación— empieza en modo
Automática. Encendida o Apagada son ajustes de la apertura actual.
OCR_AUTO_LIGHT=false sigue disponible como desactivación explícita de
diagnóstico; no es el valor por defecto del producto.

Modo automático activo no significa linterna siempre encendida. Se mantiene
la política existente: observar el p70 de luminancia en el centro del encuadre;
encender tras oscuridad persistente (p70 menor de 80 durante al menos 400 ms
y dos observaciones). La luz permanece encendida durante esa apertura para
evitar oscilaciones causadas por su propia iluminación. Apagada permite
intervenir ante reflejos. Liberar la cámara intenta apagar la linterna.

La política estima iluminación del encuadre; no demuestra que la oscuridad
sea la causa de un fallo OCR ni distingue tinta ausente, desenfoque o arrugas.
No se cambia el algoritmo de contraste ni se promete recuperar letras.
El umbral sigue pendiente de calibración en el dispositivo.

Al no haber soporte de luz, el icono informa mediante tooltip y accesibilidad.
El lector continúa funcionando y el menú permite volver a intentar un modo.
La etiqueta visible en la cámara no reproduce errores nativos.

Se conservan lectura, contador, consenso, deduplicación y tiempos de 2 s/5 s.
Se actualiza la prueba del control para el botón circular y sus opciones,
estado no disponible, accesibilidad y finalización con texto ampliado.
La apertura y el control de flash físico requieren comprobación en Samsung.

Verificación local: análisis de las fuentes cambiadas con flutter_lints 6,
sin incidencias; 33 pruebas Flutter de imagen, política de luz, control,
accesibilidad y regresión visual superadas en un entorno aislado
(Flutter 3.47.8 / Dart 3.13.7). No sustituye la suite completa del proyecto
del Mac ni demuestra el encendido del flash físico. El instalador valida
las versiones conocidas antes de escribir y conserva copia para restaurar.
