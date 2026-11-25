# RB-OCR-028 · Lectura por zonas del modelo DHL Parcel Connect

Fecha: 2026-10-31. Estado: verificación automatizada; prueba física pendiente.

## Evidencia y causa reproducida

Las capturas aportadas a las 21:12 y 21:13 muestran RB-OCR-027 instalada,
reconocimiento de DHL por texto y logotipo y el nombre y la dirección presentes
en la transcripción nativa. Sin embargo, destinatario y dirección aparecen
pendientes. La transcripción intercala una L entre la dirección y el CP y lee
el rótulo Time como Timé. La extracción anterior exigía que dirección y CP
fueran consecutivos y no reconocía el rótulo acentuado.

El texto de una captura de pantalla no contiene las coordenadas nativas del
OCR. Por eso, los tests reproducen su estructura con datos personales ficticios
y posiciones controladas; no demuestran todavía qué cajas devolverá ML Kit
para esa etiqueta en el teléfono.

## Lectura por las dos zonas indicadas por el usuario

El usuario identifica el interior del recuadro esquinado como única zona de
los datos de entrega. Se incorpora un camino específico con dos entradas OCR
posibles: cabecera del operador y recuadro del destinatario. Cuando el logotipo
DHL de la captura actual identifica el operador, solo se hace OCR del recuadro.
Si no hay logotipo válido, se comprueba el nombre en una franja de cabecera
situada por encima del recuadro y después se lee el interior. Ninguna
referencia, peso, fecha o código inferior se usa para extraer la dirección.

La localización de las cuatro esquinas utiliza geometría de imagen, sin hacer
OCR del resto de la hoja. Se requieren posiciones estables en dos imágenes.
Al detectar DHL o autorizar el modelo, se bloquea este camino durante la prueba:
si se pierden esquinas, se espera otro encuadre. No se recurre periódicamente a
OCR de toda la etiqueta ni se usa ese recurso cuando falla el recorte. Empezar
una nueva prueba, cambiar el recorrido o gestionar modelos reinicia el estado.
Otros diseños conservan el camino anterior hasta identificar este formato.

El puerto del lector de zonas no ofrece una operación OCR de imagen completa.
La lectura del nombre y la lectura del destinatario de una misma imagen cuentan
como una sola observación para confirmar la dirección. El recuadro se calcula
en cada captura; no se aplican píxeles fijos de esta fotografía a la cámara.

## Extracción y conservación de evidencia

El adaptador mantiene las cajas de las líneas de la misma llamada nativa que
produce el texto. El camino de modelos usa esa observación explícita, también
al preparar texto pequeño y al enfocar el bloque del destinatario. No se añade
otra pasada OCR para obtener posiciones ni se usa una observación anterior.

En el formato DHL Parcel Connect reconocido se buscan CP y país, con las dos
líneas de datos anteriores. Se consideran hasta dos glifos aislados de esquina
en ese tramo. Solo se eliminan de la entrada de extracción cuando su caja está
fuera de la columna del texto y a la altura del bloque. Una letra alineada con
la dirección se conserva: podría formar parte de una puerta. Las coordenadas
no válidas, líneas sin correspondencia con el texto, dos destinos candidatos,
otro operador o un país no admitido conservan la transcripción sin filtrar.

La extracción admite Timé como rótulo Time. El texto completo original se
conserva en la revisión y para comprobar la marca. Las posiciones y el filtrado
solo afectan a la interpretación de los campos; no se almacenan fotografías,
valores personales predefinidos ni coordenadas de las etiquetas en el modelo.

La confirmación conserva dos observaciones frescas coincidentes en un máximo
de dos segundos y la misma orientación. Se incluye el destinatario en la
comparación, además de dirección, CP y localidad. Un nombre diferente en la
misma dirección inicia otra confirmación. Una lectura parcial, contradictoria,
un cambio de recorrido o un reinicio invalidan la confirmación anterior.
Los campos opcionales ausentes siguen sin bloquear la aceptación.

La pantalla de cámara distingue «DATOS LEÍDOS · CONFIRMANDO» de una extracción
parcial. No se marca una observación única como confirmada.

## Verificación y límites

Se añaden once casos de lógica: esquina antes y después de dirección, margen
izquierdo/derecho, letra de puerta alineada, datos que no deben borrarse,
destinos ambiguos o extranjeros, correspondencia de cajas, recorte autorizado,
dos capturas independientes, cambio de destinatario y rótulo acentuado.
Ocho casos adicionales verifican el camino de zonas: una sola lectura con logo,
texto de cabecera seguido de destinatario, rechazo de marcas incompatibles,
esquinas ausentes o inestables, límites de cabecera, ausencia de una vuelta
periódica a toda la etiqueta y dos recortes frescos para confirmar.
El banco de lógica completo da 540 pruebas superadas y 28 omitidas. Análisis
estático de fuentes y tests con las dependencias fijadas: sin incidencias.

Se añade además una prueba Flutter del canal nativo simulado: una llamada
conserva texto y cajas hasta la extracción, sin una segunda llamada OCR. Esta
prueba y la suite Flutter completa se ejecutarán en el Mac mediante el
instalador; no se ha ejecutado aquí el motor Flutter ni ML Kit en Android.

La regla espacial necesita cajas horizontales coherentes en el resultado OCR.
No reconstruye texto ilegible, no valida el portal y no transforma una marca
visible en un transportista de última milla confirmado. El seguimiento y el
registro operativo del paquete permanecen fuera de esta aceptación de lectura.

## Instalación y comprobación física

Ejecutar `riderbiz_modelos_etiquetas_v6.py --run` desde apps/mobile.
Actualización acumulativa con comprobación de fuentes, copia previa y
restauración protegida. El instalador exige formato, análisis y toda la suite
Flutter antes de abrir la cámara. Los registros siguen en Escritorio/registros.
Con diagnóstico activo aparece **RB-OCR-028**, y el registro incluye el booleano
`spatial_filtered` y el estado `REAL_DHL_ZONES` con
`full_frame_ocr=false`, sin nombres, direcciones ni valores personales.

Mantener las cuatro esquinas y la marca visibles; esperar dos lecturas frescas
del recuadro después de su localización inicial. Comprobar
destinatario, dirección, CP y localidad, el modelo aplicado y el estado de
confirmación. La validez en el dispositivo sigue pendiente hasta esa prueba;
la captura no debe aceptarse mediante valores copiados del ejemplo.
