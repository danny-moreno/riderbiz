# RB-OCR-009 · Comparacion con fotogramas directos

## Estado

PREPARADO el 2026-10-27. El registro Android posterior al diagnostico del filtro
incluye dos muestras: OCR_NATIVE 109 ms con chars=0 y 86 ms con chars=2. Ninguna
contiene campos reconocidos de la muestra. En estas dos llamadas el rechazo se
produce porque no llega texto util, antes de poder validar el destino.

Estos dos tiempos no son una media ni un percentil y no incluyen toda la espera
hasta confirmar. No prueban la causa optica ni una incompatibilidad de formato.
El registro compartido no incluye OCR_CAMERA ni los metadatos iniciales
OCR_FRAME. La recuperacion de memoria observada no acredita por si sola que
sea la causa de la demora.

## Comparacion acotada

OCR_DIRECT_FRAMES=true omite la ventana de seleccion por contraste: copia un
solo fotograma elegible y lo envia inmediatamente a la sesion. Asi elimina la
espera de seleccion de 120 ms y las copias y puntuaciones adicionales de esa
ventana. No se promete una mejora de precision ni de latencia final: hay que
comparar fisicamente con la misma etiqueta, distancia, luz y orientacion.

La opcion es de compilacion y su valor por defecto es false. Sin ella se
mantiene el camino anterior. Ambas opciones conservan:

- Flujo continuo, sin pulsar para cada lectura.
- Una lectura en vuelo y descarte de fotogramas durante el procesamiento.
- Intervalo minimo de 350 ms entre envios directos.
- Resolucion high y configuracion de enfoque/exposicion existentes.
- Dos lecturas completas coincidentes dentro de la ventana temporal, sin
  combinar campos de distintas lecturas ni relajar el marcador sintetico.
- Prevencion de duplicados, limpieza de buffers y cancelacion por ciclo de vida.
- Camara completa, confirmacion de dos segundos y zona visual de cinco segundos.

OCR_FRAME se amplia con dimensiones, stride, longitud del buffer, orientacion
del sensor/dispositivo, rotacion enviada y opcion directa. Se registra una sola
vez por apertura con OCR_DIAGNOSTICS=true; no muestra texto ni pixeles.

## Verificacion pendiente

Ejecutar el analisis y las pruebas OCR existentes; realizar la comparacion en
Android. No se considera resuelto el problema por pasar pruebas con textos
preparados. No se modifica la integracion iOS ni se autoriza informacion real.

Referencia tecnica: https://developers.google.com/ml-kit/vision/text-recognition/v2/android
La guia destaca la calidad y el tamano del texto en pixeles, y recomienda
descartar nuevas imagenes mientras el detector este procesando.
