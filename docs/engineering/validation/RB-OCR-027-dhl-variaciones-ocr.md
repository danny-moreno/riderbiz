# RB-OCR-027 · Variaciones OCR del bloque DHL

Fecha: 2026-10-31. La prueba física de esta revisión sigue pendiente.

## Evidencia y reproducción

El usuario aporta dos capturas de las 20:51. El OCR vuelve a obtener el nombre y la dirección, pero presenta la cabecera como CONNECTL., introduce una L aislada entre nombre y dirección, y coloca 07kg después de SPAIN antes de los rótulos logísticos reconocidos con errores. El análisis anterior exigía CONNECT como palabra completa, tres líneas consecutivas antes del país y un rótulo logístico exacto inmediatamente después del área de dirección. Esas condiciones rechazaban la estructura real de esta observación.

Se reproduce privadamente el texto exacto nuevo y también el texto exacto anterior de las 19:13. La revisión actual extrae en ambos los campos de destinatario y dirección conservando el texto completo original. Los tests distribuidos utilizan personas y referencias de ejemplo; los datos reales no se convierten en valores predefinidos del modelo.

## Ajustes acotados

- La cabecera acepta los fragmentos de encaminamiento 2L, L, I o 1 que el OCR puede unir a CONNECT. Sigue exigiendo DHL PARCEL y no acepta palabras como CONNECTION, CONNECTED o CONNECTOR.
- El país cierra el bloque, seguido por un rótulo logístico, peso con unidad, fecha o referencia de encaminamiento. Ya no depende de que «Created» o «Reference» estén escritos sin errores si los datos de peso o fecha delimitan el bloque.
- Se permiten hasta dos filas de glifos aislados de esquina (L, I, barra o marcas de ángulo) entre el nombre y la dirección. Una fila después de la dirección puede ser una unidad o puerta y no se elimina por esta regla. No se eliminan palabras, números o filas arbitrarias. El texto original sigue incluyendo esos glifos en la revisión.
- Se conservan los controles de nombre, dirección con número, CP y localidad. Los valores se extraen de esta lectura. Un código de seguimiento sin espacios no se interpreta como calle.
- Un país extranjero posterior, otra dirección postal posterior, dos candidatos de destinatario o dos cabeceras impiden forzar esta plantilla. Las filas de remitente se mantienen separadas.

La plantilla sigue siendo específica del formato DHL Parcel Connect doméstico observado. No es un reconocimiento universal de cualquier diseño DHL ni una corrección automática de cualquier error OCR.

## Verificación

Los dos textos OCR completos aportados se verifican con su destinatario y dirección esperados y con conservación exacta del texto original. Se añaden nueve casos automatizados a los doce de la plantilla: cabeceras con fragmentos unidos, glifos aislados y su límite, datos que no deben descartarse, delimitadores logísticos alternativos, remitente con destino extranjero, dos candidatos y confirmación repetida de la estructura ruidosa y lectura del bloque enfocado con un glifo antes de la calle.

Se ejecuta el banco completo anterior, conservando sus 28 omisiones, y el análisis estático de todas las fuentes y tests con las dependencias fijadas. El instalador vuelve a exigir la suite Flutter completa en el Mac antes de abrir la cámara. No se ejecuta el motor Flutter ni ML Kit físico en este entorno.

## Versión y uso

La revisión incorpora, bajo los tiempos de lectura y con diagnóstico activo, **Versión del lector: RB-OCR-027**. El instalador v5 activa ese diagnóstico para poder verificar que la captura corresponde a la versión instalada.

Instalar `riderbiz_modelos_etiquetas_v5.py --run`. El instalador acumulativo conserva las revisiones anteriores, comprueba fuentes, hace copia previa y registra formato, análisis, pruebas y cámara en **Escritorio/registros**. Los modelos personales y la referencia postal guardada se conservan.

Enfocar la etiqueta DHL y revisar los campos. Cuando se aplique la extracción textual debe aparecer **DHL Parcel Connect · bloque de texto**. Los campos opcionales ausentes siguen sin bloquear una dirección esencial válida; los datos de dirección deben repetirse en observaciones distintas. No se inventa una calle a partir del CP ni se valida el portal mediante esta extracción.
