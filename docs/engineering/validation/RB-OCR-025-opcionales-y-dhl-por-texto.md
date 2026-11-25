# RB-OCR-025 · Campos opcionales y recuperación DHL por texto

Fecha: 2026-10-31. Validación física pendiente.

## Solicitudes y evidencia

El usuario pide que la ausencia de datos opcionales como barrio o provincia no impida aceptar la lectura. Durante el cambio aporta una captura de la revisión de lectura de las 18:45: DHL identificado por texto, CP 31610 y localidad propuesta disponibles, pero destinatario y dirección pendientes y sin modelo aplicado.

La guía anterior requería un logotipo DHL en la misma captura. La ruta general, además, solo extraía direcciones con prefijos de vía; la línea de la etiqueta real aportada no empieza por «Calle». La captura no muestra el texto OCR desplegado, por lo que todavía hay que verificar qué caracteres obtiene el dispositivo. El cambio corrige esas condiciones del lector; no acredita una prueba de cámara superada.

## Aceptación y campos opcionales

| Datos | Regla |
| --- | --- |
| Dirección, CP y localidad | Deben tener valor, ser coherentes y repetirse en capturas distintas según el consenso existente. |
| Barrio, provincia, municipio de referencia | Su ausencia no bloquea la aceptación; las filas sin valor se omiten. |
| País leído y marca leída como texto | Datos complementarios. La configuración del recorrido y la identificación visual siguen siendo fuentes independientes. |
| Destinatario | Se mantiene como dato candidato leído; no se inventa a partir del código postal. La recuperación dirigida intenta obtenerlo si falta. |

La pantalla indica **Lectura aceptada** cuando la dirección supera la validación anterior. Si la localidad procede de una propuesta postal, conserva su indicación y procedencia. La aceptación de lectura no convierte la propuesta en una comprobación del portal ni crea un registro de entrega.

Los valores opcionales no se rellenan artificialmente ni se marcan como encontrados. Cuando existen, siguen visibles. Un campo esencial vacío o con solo espacios no cuenta como completo. Los conflictos postales y entre señales de operador siguen bloqueando la aceptación. Un cambio de datos opcionales no reinicia la repetición de dirección.

## Recuperación del destinatario DHL

La geometría de las cuatro esquinas se detecta de forma independiente. Para usarla se exige evidencia DHL de la captura actual: logotipo, o texto DHL sin contradicción con otra marca de transporte. Las esquinas solas no identifican al operador.

Con logotipo sigue disponible la vía dirigida anterior. Si el logotipo no se detecta y el OCR general reconoce DHL pero no obtiene la dirección o el destinatario, se comprueba la estabilidad del bloque en dos capturas frescas y se ejecuta una lectura enfocada de su interior.

Esta recuperación puede añadir UNA llamada OCR nativa en esa observación. No se activa si la lectura general ya contiene dirección y destinatario. Un fallo de preparación o lectura de la recuperación conserva el texto general ya obtenido y no lanza una tercera llamada. La señal DHL por texto se transmite por separado; no se inserta como parte de la dirección o del nombre.

El recorte excluye el remitente y los códigos en las dos muestras conocidas. Dentro del bloque se mantiene la extracción contextual de la línea anterior al CP aunque no tenga prefijo de vía. El destinatario y la dirección solo se obtienen del OCR, nunca se copian de la foto de ejemplo o de un perfil guardado.

Cambiar de operador, perder las esquinas o exceder la ventana temporal invalida la evidencia. Las lecturas dirigidas no cuentan como dos capturas por tener dos llamadas OCR. El reconocimiento por texto que autoriza la recuperación pertenece a la misma imagen que se recorta.

## Validación y prueba en el teléfono

Se añaden nueve pruebas sobre campos opcionales, valores vacíos, visibilidad, repetición y conflictos, y cuatro sobre recuperación DHL por texto y conservación separada de esa evidencia. Se mantienen las 487 pruebas previas y las 28 omisiones anteriores. El análisis estático se realiza con paquetes fijados y fuentes oficiales del framework. El motor Flutter y ML Kit nativo deben probarse en el Mac/Samsung.

Tras instalar, enfocar la etiqueta DHL completa con su encabezado y sus cuatro esquinas. Cuando se use el bloque debe aparecer **DHL Parcel Connect · destinatario esquinado** en la revisión. Comprobar destinatario y dirección y desplegar **Ver todo el texto reconocido** si siguen pendientes. Esa salida distingue un problema de reconocimiento de caracteres de un problema de extracción.

El instalador acumulativo v3 permite partir de las revisiones RB-OCR-022, 023 o 024 reconocidas; conserva el editor ampliado, modelos personales y referencia postal. Ejecuta formato, análisis y suite Flutter completa antes de abrir la cámara. Todos los registros del usuario permanecen en **Escritorio/registros**. No se modifica la base SQLite principal ni se borra información del teléfono.
