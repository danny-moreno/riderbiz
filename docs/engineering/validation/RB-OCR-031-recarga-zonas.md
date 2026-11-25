# RB-OCR-031 · Recarga de zonas después del guardado

Fecha: 2026-11-01. Corrección de la excepción aportada en
riderbiz_error_zona_v8.txt. La ejecución Flutter en el Mac sigue pendiente.

## Causa identificada

La prueba «zone editor commits selected locality and returns after saving»
falla con «setState() callback argument returned a Future». La traza señala
CaptureZonesScreenState._edit, al regresar del editor y recargar la lista.
La forma `setState(() => _loading = widget.store.zones())` devuelve el Future
de la asignación desde la función flecha. Flutter rechaza ese valor en debug.
La ausencia posterior de «Zona A» es una consecuencia de esa excepción.

## Corrección acotada

Se crea el Future de lectura antes de llamar a setState. El callback es un
bloque síncrono que asigna ese Future al estado y devuelve void. FutureBuilder
sigue gestionando el resultado y sus errores.

Se corrigen seis puntos con el mismo patrón:

- Lista de zonas al volver del editor y al reintentar una lectura fallida.
- Lista de paquetes al reintentar una lectura fallida.
- Host de modelos al publicar modelos guardados y al reintentar su carga.
- Configuración postal al reintentar su carga.

No cambian tablas, reglas de asignación, contador, tiempos de aviso, datos
guardados ni el algoritmo OCR. La versión visible pasa a RB-OCR-031.

## Verificación

La prueba que detectó el fallo se conserva sin omitirla ni suavizar sus
comprobaciones: debe guardar la cobertura y encontrar «Zona A». Se añaden dos
pruebas Flutter para los reintentos de lectura de zonas y paquetes después de
un fallo inicial. La suite de widgets de asignación tiene ahora cinco casos.

Análisis estático completo con las dependencias fijadas: sin incidencias.
Banco de lógica y SQLite nativo: 571 pruebas superadas y 28 omitidas. Estas
comprobaciones no equivalen a ejecutar widgets con el motor Flutter. El
instalador vuelve a exigir análisis y toda la suite Flutter en el Mac antes
de abrir la cámara. No se ha ejecutado ese motor en este entorno.

## Entrega

riderbiz_modelos_etiquetas_v9.py es acumulativo, admite las fuentes de v8,
hace copia previa y mantiene la restauración protegida. Los registros siguen
en Escritorio/registros. No se borra ni migra la base de datos de asignaciones.

Tras superar las pruebas en el Mac, la validación física pendiente consiste en
crear una zona con su CP y localidad, comprobar la asignación automática,
mantener la misma etiqueta sin aumentar de nuevo el contador y verificar la
recuperación de los paquetes y zonas al volver a abrir la aplicación.
