# RB-OCR-006 - Recuadro de zona superior derecho

## Estado

PREPARADO el 2026-10-27. Pendiente de analisis, pruebas y validacion Android.

## Comportamiento solicitado

Ventana cuadrada superpuesta en la esquina superior derecha, con identificador
grande, animacion de entrada y salida y mayor tiempo de lectura.

Se prepara una duracion de 5 segundos: entrada de 200 ms, permanencia de
4600 ms y salida de 200 ms. El aviso verde LEIDO conserva sus dos segundos.
Una lectura nueva sustituye de inmediato la zona anterior y reinicia el aviso;
no se bloquea la captura ni se encolan zonas antiguas. Las reconstrucciones
de pantalla sin nueva lectura no prolongan el aviso.

El recuadro es adaptable, entre 84 y 128 pixeles logicos de lado. Los controles
respetan SafeArea y la imagen continua ocupando el fondo completo.
Las animaciones reducidas del sistema muestran el recuadro estatico con el
mismo tiempo. Finalizar y nueva prueba conservan su comportamiento anterior.

## Fuente del identificador

El componente recibe una zona opcional. El prototipo no tiene conectado un
servicio de asignacion de zonas. Sin valor muestra SIN ASIGNAR tras la lectura;
no interpreta Z00 de la etiqueta como una zona de carga.

Para validar solo la presentacion se permite SYNTHETIC_OCR_ZONE=A mediante
dart-define. Ese valor es fijo para el lote experimental y aparece marcado
PRUEBA. Solo se aceptan de 1 a 8 caracteres A-Z, 0-9 o guion. No deriva una
zona del CP, direccion, operador, referencia SYN ni optimizador.

Esta configuracion no constituye sectorizacion ni clasificacion funcional de
paquetes. La futura integracion debera proporcionar la zona asignada a cada
paquete, en lugar del valor fijo de prueba.

## Verificacion pendiente

Cinco pruebas adicionales: forma y ubicacion, permanencia hasta cinco segundos,
sustitucion por la zona de la lectura siguiente, ausencia de zona inventada y
ausencia de reinicio por reconstruccion con finalizar accesible.

Las 38 pruebas anteriores no acreditan este cambio. Tampoco resuelve por si
solo el enfoque ni la demora de lectura observados; RB-OCR-005 recoge el ajuste
y diagnostico optico pendiente de comprobar en el dispositivo.
