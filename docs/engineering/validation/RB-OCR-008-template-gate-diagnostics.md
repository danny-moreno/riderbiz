# RB-OCR-008 · Diagnostico del rechazo de formato

## Estado

PREPARADO el 2026-10-27. La ultima ejecucion comunicada del analisis no
presento incidencias y las 59 pruebas OCR pasaron tras corregir dos caracteres
de control introducidos por el instalador en el patron GLS. La prueba fisica
posterior sigue sin proporcionar una lectura fiable: se observo OCR_NATIVE
sample=100 elapsed_ms=312 y OCR_PARSE status=template fields=0 issues=0.

El tiempo corresponde a una muestra, no a un benchmark. Que termine la llamada
nativa no acredita que se hayan reconocido las palabras o campos necesarios.
Los avisos qdgralloc y el HTTP 200 de TransportRuntime no permiten atribuir la
causa del rechazo al enfoque, a la red o al controlador grafico.

## Diagnostico acotado

Se incorpora OCR_GATE con el mismo numero de muestra que OCR_PARSE: primeras
tres llamadas y despues cada diez, solo si OCR_DIAGNOSTICS=true. No se cambia
la configuracion de camara, el parser, la seleccion de fotogramas, los requisitos
para confirmar, los contadores del lote ni las animaciones.

Los mensajes contienen exclusivamente nombres fijos, cantidades y booleanos:

- gate: empty, text_limit, line_limit, marker_missing, legacy_selected,
  legacy_multiple, gls_structure, gls_incomplete o gls_valid.
- chars y lines: longitud y numero de lineas no vacias.
- gls_marker: resultado del metodo supports del parser existente.
- marker_words: cuantas de las siete palabras distintas del aviso sintetico
  aparecen en el texto normalizado. No acredita su orden ni su pertenencia a
  una misma linea; este recuento nunca habilita una lectura.
- legacy_markers, gls_tokens y operator_lines: cantidades de coincidencias.
- reference_lines, recipient_lines, street_lines, destination_lines y
  country_lines: cantidades de lineas que encajan con los patrones actuales
  de la muestra sintetica, sin registrar sus valores.

Los recuentos auxiliares son diagnosticos. El resultado del parser actual
sigue siendo la autoridad para aceptar o rechazar una lectura. El texto se
utiliza en memoria durante la llamada; este ajuste no incorpora almacenamiento
de imagenes, texto OCR, referencias, direcciones ni mensajes nativos, ni anade
transmisiones externas. No constituye una auditoria de la telemetria del SDK.

## Verificacion

Se preparan ocho pruebas de clasificacion, rechazo y contenido permitido del
informe. Quedan pendientes la ejecucion en Flutter, el analisis y la prueba
Android con las mismas muestras sinteticas, anotando OCR_CAMERA, OCR_FRAME y
OCR_GATE junto con OCR_NATIVE/OCR_PARSE. No se registra como resuelto el
problema fisico ni se acredita funcionamiento con etiquetas reales o en iOS.
