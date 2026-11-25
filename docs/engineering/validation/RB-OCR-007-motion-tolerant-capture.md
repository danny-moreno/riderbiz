# RB-OCR-007 - Lectura con movimiento moderado

## Estado

PREPARADO el 2026-10-27. Analisis, pruebas y validacion fisica pendientes.

## Observacion recibida

El usuario informa de dificultad de lectura al mover el dispositivo. Una
muestra del diagnostico indica OCR_NATIVE elapsed_ms=109 y OCR_PARSE template.
Es evidencia de una llamada nativa completada y rechazo posterior del formato;
no mide la latencia media ni demuestra que el enfoque este resuelto.

## Seleccion de fotogramas

Se recogen hasta tres candidatos durante una ventana de 120 ms y se conserva
uno, clasificado por contraste local de luminancia NV21. El calculo usa una
rejilla de muestras y diferencias locales; no es una medida calibrada de
nitidez y puede favorecer ruido o reflejos. No reconstruye texto perdido por
desenfoque ni compensa geometricamente el movimiento.

Solo se conserva una copia de imagen seleccionada entre fotogramas; al comparar
un candidato nuevo pueden coexistir brevemente dos buffers. Las copias descartadas se
ponen a cero. El fotograma elegido se transfiere a la sesion OCR, que lo limpia
al terminar. Salida, finalizacion, segundo plano y cambio de geometria descartan
la seleccion pendiente. Los buffers y copias internos del SDK quedan fuera de
esta garantia acotada de propiedad Dart.

Se mantiene una sola solicitud OCR en vuelo. La seleccion introduce hasta
120 ms antes de enviar el candidato; no se promete una mejora de latencia sin
medirla. Las ventanas nuevas mantienen un intervalo minimo de 350 ms.

## Coincidencia temporal

Se exigen dos lecturas completas de los mismos campos dentro de una ventana
de validez de 2000 ms. Entre ellas puede haber lecturas incompletas o un texto
no interpretable. No se unen campos de distintos fotogramas. Una referencia
parcial diferente, campos completos contradictorios, cambio de orientacion o
caducidad invalidan la coincidencia anterior.

La caducidad se comprueba con reloj monotono al terminar cada lectura; no es
una garantia de borrado de cadenas a tiempo fijo. Clear y dispose descartan
el candidato. La deduplicacion de referencias del lote sigue vigente.

## Marcador de la muestra GLS

El marcador ficticio conserva todas sus palabras, pero admite salto de linea,
guion tipografico o guion omitido por OCR. No se corrigen letras o numeros de
referencias, nombres ni direcciones. Dos marcadores siguen rechazandose.

Los avisos de dos segundos, el recuadro de zona de cinco segundos y el enfoque
automatico preparado anteriormente se conservan. La zona A sigue siendo solo
una configuracion visual de PRUEBA, sin sectorizacion automatica.

## Verificacion pendiente

Dieciseis pruebas nuevas: cinco de seleccion y limpieza, siete de coincidencia
temporal sin mezcla y cuatro del marcador. Las 43 pruebas anteriores no
acreditan este ajuste. Se requiere comparar, sobre las mismas etiquetas
sinteticas, lectura con dispositivo quieto y con movimiento suave, sin exigir
una captura manual por etiqueta ni probar con datos reales.

El recorte de pantalla completa sigue siendo solo visual; el OCR recibe el
fotograma entero. Un movimiento intenso o una imagen sin detalle legible puede
seguir impidiendo la lectura. El problema iOS Pods_Runner sigue pendiente.
