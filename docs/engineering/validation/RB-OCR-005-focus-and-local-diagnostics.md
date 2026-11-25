# RB-OCR-005 - Enfoque y diagnostico local de lectura

## Estado

PREPARADO el 2026-10-27 tras observar imagen desenfocada, avisos de fallo y
lectura lenta en Samsung SM-X210. La suite OCR previa registro 38 pruebas
superadas y analyze sin incidencias. La validacion fisica de camara completa
queda abierta por este problema; no se registra como aprobada.

## Ajuste acotado

Se solicitan enfoque automatico y exposicion automatica tras iniciar el flujo.
Si el controlador declara soporte, se solicita enfoque y medicion de luz en el
centro. Una funcion no soportada no cierra la camara y no muestra errores
nativos. Los fotogramas recibidos mientras se configuran estos controles se
descartan. No se configura el enfoque de nuevo en cada fotograma.

Estas llamadas solicitan un comportamiento al dispositivo: no acreditan que
la lente ya haya alcanzado el enfoque ni que exista autoenfoque continuo en
cualquier hardware. La eficacia requiere comprobarse fisicamente.

Se mantiene ResolutionPreset.high, muestreo minimo de 350 ms, una solicitud en
vuelo y dos lecturas completas coincidentes. No se promete una mejora temporal
antes de medir; no se amplian resolucion ni concurrencia a ciegas.

## Diagnostico opcional

Solo con OCR_DIAGNOSTICS=true se emiten lineas locales:

- OCR_CAMERA: soporte y resultado booleano de configuracion.
- OCR_FRAME: ancho, alto, numero de planos y si el formato declarado es NV21.
- OCR_NATIVE: tiempo de llamada a ML Kit, incluido el puente nativo.
- OCR_PARSE: estado complete/incomplete/template/native_error y cantidades
  de campos e incidencias.

OCR_NATIVE y OCR_PARSE se registran en las tres primeras muestras y despues
cada diez. No incluyen imagenes, texto OCR, valores de campos, referencias,
direcciones, coordenadas ni mensajes nativos. No se anaden archivos de log ni
envios externos. Sin la variable de compilacion no se emiten estos mensajes.

Un OCR_NATIVE rapido con OCR_PARSE incomplete/template apunta a un problema
de extraccion, encuadre o reconocimiento del formato, no demuestra lentitud
del motor. El tiempo hasta confirmar tambien depende de dos lecturas validas
y de la nitidez. Estas medidas no son un benchmark ni prueban la causa solas.

El recorte de pantalla completa es solo visual: el analizador sigue recibiendo
el fotograma completo. La etiqueta debe estar centrada y el texto nitido.

## Verificacion pendiente

Analisis, suite OCR y prueba Android en modo profile con las mismas dos
etiquetas sinteticas. Comparar nitidez con la app Camara del dispositivo a una
distancia e iluminacion semejantes y recopilar solo las lineas OCR_* indicadas.
No se valida informacion real ni se resuelve iOS.
