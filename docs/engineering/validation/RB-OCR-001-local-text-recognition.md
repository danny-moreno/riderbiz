# RB-OCR-001 · Primera prueba de lectura local de texto

## Estado

Validación inicial Android completada el 2026-10-26 con una etiqueta sintética. Comprobaciones iOS en curso.

La fuente principal prevista es el texto impreso de las etiquetas.
No requiere API de operadores, códigos QR ni códigos de barras.

## Alcance de esta entrega

- Entrada experimental separada: lib/ocr_validation_main.dart.
- Android, cámara trasera, fotograma NV21 copiado en memoria y audio desactivado.
- camera 0.12.1 y google_mlkit_text_recognition 0.17.1.
- ML Kit para texto latino mediante un adaptador reemplazable.
- Lectura automática; se descartan fotogramas concurrentes y referencias repetidas.
- Reutiliza OperatorIdentifier con perfiles ficticios ALFA/BETA.
- Extrae solo las claves autorizadas del formato sintético de esta prueba.
- Descarta resultados tardíos al borrar, salir o pasar a segundo plano.
- La lectura se mantiene en memoria. No se guardan fotografías, OCR completo,
  paquetes ni datos de destinatario en SQLite en esta entrega.
- Se sobrescribe la copia de bytes propiedad de la sesión tras procesarla.
- No se imprimen textos reconocidos ni errores nativos completos.

La plantilla está en tools/label-ocr/synthetic_label.html. No representa
un domicilio real; el código postal 00000 es deliberadamente ficticio.
La marca sintética ayuda a limitar el prototipo, pero no certifica la
ausencia de datos reales en cualquier material que alguien decida capturar.

## Validación prevista

Pruebas unitarias de extracción, claves omitidas, duplicados, operador ambiguo,
datos fuera de la plantilla, errores saneados, búferes propios, lecturas
simultáneas y resultados tardíos. El adaptador nativo y la cámara requieren
validación en la Samsung SM-X210 con la plantilla impresa o en otra pantalla.

La compilación Android y la prueba física de OCR en la Samsung SM-X210
fueron comunicadas como correctas. Véase la validación manual registrada.

## Límites

- El parser reconoce un formato de prueba explícito; no interpreta todavía
  distribuciones arbitrarias de etiquetas de operadores reales.
- Los campos se muestran para revisión; no se editan ni se registran paquetes.
- No se han integrado deduplicación de paquetes, geocodificación ni rutas.
- No es un perfil postal europeo ni un validador de direcciones reales.
- Las coincidencias del operador son reglas, no probabilidades calibradas.
- Borrar referencias y sobrescribir el búfer propio no garantiza eliminación
  física de copias internas del SDK, sistema, canal nativo o cadenas de Dart.
- No acredita captura segura frente a snapshots, trazas internas de terceros
  ni todo el ciclo de cifrado y eliminación definido en ADR-003.
- El proyecto iOS y el Podfile se configuran para un mínimo de 15.5.
  La compilación para simulador debe comprobarse; la lectura física en iPhone
  y la adaptación de la captura de cámara iOS siguen pendientes.
- Windows, macOS y web no forman parte de esta prueba del motor OCR.

Solo se autoriza el uso sintético ya establecido. La arquitectura de datos
personales y su activación siguen sujetas a ADR-003. No se modifica ningún ADR.

## Fuentes consultadas el 2026-10-26

- https://developers.google.com/ml-kit/vision/text-recognition/v2/android
- https://pub.dev/packages/google_mlkit_text_recognition/versions/0.17.1
- https://pub.dev/packages/camera/versions/0.12.1
- https://pub.dev/packages/camera_android_camerax/changelog
- https://github.com/flutter-ml/google_ml_kit_flutter/tree/develop/packages/google_mlkit_commons


## Validación manual Android del 2026-10-26: flujo inicial bajo demanda

Dispositivo: Samsung SM-X210. Material: plantilla sintética del repositorio.

El usuario confirmó:
- Lectura del texto y presentación de los campos de la etiqueta.
- Descarte explícito de los datos mostrados.
- Lectura vacía al volver del segundo plano y cámara disponible para otra lectura.

También se comunicaron diez pruebas unitarias superadas, compilación del APK
correcta y flutter analyze sin incidencias tras los ajustes de estilo.

La comprobación no acredita precisión sobre etiquetas arbitrarias,
eliminación forense, funcionamiento en modo avión ni validación física iOS.

## Lectura automática: cambio preparado el 2026-10-26

La cámara comienza a reconocer texto al abrir esta entrada experimental.
No hay botón ni confirmación manual por etiqueta. Se solicita un fotograma
como máximo cada 350 ms y se exige coincidencia de todos los campos extraídos
en dos lecturas consecutivas completas antes de emitir confirmación.

El aviso verde dura 800 ms y no suspende la captura de la etiqueta siguiente.
Una referencia ya confirmada no vuelve a incrementar el contador ni genera
otra confirmación mientras continúe el lote en memoria. Una lectura incompleta
no se confirma y muestra una indicación para reencuadrar.

La confirmación acredita lectura del formato sintético, no registro persistente
de un paquete. Se conservan en memoria las referencias vistas y, durante el
aviso, los campos de la última lectura. No se integra todavía el alta en SQLite,
la contabilización ni la preparación de paradas. Reiniciar la prueba o pasar
a segundo plano descarta el lote; no existe deduplicación tras reiniciar.

La validación física Android anterior correspondió al flujo bajo demanda.
El flujo continuo y sus ocho pruebas adicionales están pendientes de ejecución.
Dos lecturas coincidentes reducen inestabilidad entre fotogramas; no garantizan
exactitud, confianza calibrada ni detección de referencias mal reconocidas.

La suite previa al cambio continuo registró 307 pruebas superadas y 28 omitidas.
El intento de compilación iOS falló al enlazar Pods_Runner. El diagnóstico y la
corrección de esa integración siguen pendientes.


## Perfil sintetico GLS preparado el 2026-10-26

Se agrega lectura de las dos muestras ficticias descritas en RB-OCR-002-gls-synthetic-layout.md, conservando ALFA/BETA. Los fixtures de texto provienen del PDF sintetico, no de la camara. Analisis, pruebas Flutter y validacion fisica de GLS quedan pendientes.


## Correccion de la ventana de captura preparada el 2026-10-26

RB-OCR-003-camera-capture-layout.md registra la distribucion recuperada, camara adaptable y banda inferior separada. Finalizar detiene la lectura y muestra el contador del lote. Validacion de este cambio pendiente.

## Captura completa y aviso animado preparados el 2026-10-27

RB-OCR-004-fullscreen-animated-capture.md sustituye la banda separada por camara con recorte visual y controles superpuestos. El aviso dura 2000 ms en total. Analisis, pruebas y validacion fisica de este cambio quedan pendientes.
