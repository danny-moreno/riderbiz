# RB-UI-013.1 · Corrección del pintado de tarjetas

El extracto de pruebas del Mac identifica un fallo en
`cards keep gradient and tap handling across an appearance change`:
dos píxeles interiores son blancos. Las dos pruebas de botones del mismo
extracto pasan. Es un fallo real de implementación, no una expectativa obsoleta.

Material pinta su fondo a través de PhysicalShape y usa ShapeBorder.paint para
el borde; no invoca paintInterior. Se retira ese uso incorrecto de ShapeBorder
y se pinta el degradado mediante Ink/ShapeDecoration dentro del Material,
por debajo de textos, controles y efectos de pulsación.

Las tarjetas de la app usan ahora el componente explícito. Los avisos y paneles
inferiores aplican la misma capa, preservando contenido, acciones y geometría.
Las superficies transparentes se dejan pasar sin rellenarlas. Se conserva la
prueba de píxeles claro/oscuro y pulsaciones, aplicada al componente de tarjeta
que utiliza la app, y se cubren los avisos y los paneles inferiores.

No se modifican datos, tarifas, contabilidad, reglas de lectura o asignación,
geometría de rutas ni progreso de entregas. El panel GPS mantiene opacidad 0,8.
Los tres archivos antiguos de validación se editan por contextos mínimos.

Validado aquí: análisis Dart de componentes y pruebas modificadas y pantallas
con dependencias locales disponibles; pruebas Python de instalación, integridad,
idempotencia, bloqueo de conflictos y restauración. No hay motor Flutter local:
la ejecución de widgets y la instalación Android quedan pendientes del Mac.
El instalador exige todas las pruebas sin omisiones antes de instalar.
