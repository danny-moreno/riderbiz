# RB-OCR-003 - Distribucion de la captura continua

## Estado

PREPARADO el 2026-10-26. Pendiente de analizar, probar y verificar en Android.

## Acuerdo recuperado

El flujo acordado el 2026-09-04 prioriza la camara, aproximadamente el 60-65 %
de la pantalla, con encabezado compacto y confirmacion separada en una banda
inferior. La lectura es continua, sin captura ni aceptacion manual por paquete.
Durante la lectura, la accion ordinaria es FINALIZAR LECTURA.

El prototipo anterior usaba un alto fijo de 280 pixeles logicos y una relacion
de aspecto externa adicional. En tablet dejaba una vista pequena y no seguia
la prioridad visual acordada.

## Correccion preparada

- Camara: 68 % del espacio util bajo el encabezado; aproximadamente el 60-65 %
  de una pantalla vertical segun barras del sistema y dimensiones.
- La vista CameraPreview conserva su propia relacion de aspecto y muestra el
  encuadre completo con bandas negras si son necesarias, sin estirar ni ampliar
  artificialmente la imagen. Se elimina la relacion externa adicional.
- El resto del espacio aloja avisos y el boton FINALIZAR LECTURA.
- El area de camara mantiene su tamano cuando cambia el resultado.
- Las confirmaciones se muestran debajo de la camara, sin tapar la etiqueta.
- En pantallas bajas o con texto grande, solo el contenido del aviso puede
  desplazarse; el boton de finalizar permanece accesible.
- Finalizar detiene la camara, invalida el OCR en vuelo, descarta el lote en
  memoria y muestra un resumen con el numero de referencias ya confirmadas.
- Nueva prueba vuelve a abrir la camara e inicia un lote vacio.

Se conservan las dos lecturas coincidentes y el aviso no bloqueante de 800 ms
del flujo experimental mas reciente, probado el 2026-10-26. El acuerdo anterior
de producto contemplaba 2000 ms: este cambio no modifica el temporizador.

No se asignan zonas de carga ni se interpreta Z00 como una zona real.
La banda LEIDO / Colocalo en / ZONA requiere una asignacion de zona verificada
que este prototipo aun no calcula. Sonido, vibracion, su configuracion global
y preparacion automatica de ruta quedan pendientes de integracion.
Por tanto, se corrige la distribucion de captura; no se declara implementado
todo el flujo definitivo del producto.

## Verificacion pendiente

Cuatro pruebas de widgets verifican tamanos de movil y tablet, estabilidad
de la camara durante el aviso, ausencia de solapamiento y acceso al boton con
texto grande. No inicializan hardware ni prueban la imagen de una camara real.

En Android se comprobaran las dos etiquetas GLS, ausencia de duplicados,
legibilidad con camara ampliada, finalizacion y nueva prueba. Los 30 tests OCR
y los 327 tests de la suite previos al cambio siguen siendo evidencia del
estado anterior; no acreditan esta correccion visual.

iOS conserva pendiente el fallo de enlace Pods_Runner registrado anteriormente.

## Validacion de la version anterior y cambio de diseno

El 2026-10-27 el usuario comunico analyze sin incidencias, 34 pruebas OCR superadas y confirmo los cuatro puntos fisicos de camara ampliada, banda inferior, lectura de dos etiquetas sin duplicados y finalizar/nueva prueba. Despues indico que faltaba la animacion aprobada y autorizo el diseno de camara completa con controles superpuestos. RB-OCR-004 documenta esa sustitucion, todavia pendiente de validacion.
