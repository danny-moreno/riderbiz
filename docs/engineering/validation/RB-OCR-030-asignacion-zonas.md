# RB-OCR-030 · Asignación local de paquetes a zonas

Fecha: 2026-11-01. Estado: implementación revisable, comprobaciones de lógica
y análisis estático. Prueba del nuevo guardado en el Samsung pendiente.

## Base validada y petición

La grabación Screen_Recording_20261101_000116.mp4 y las capturas
Screenshot_20261101_000547.jpg y Screenshot_20261101_000602.jpg confirman que
RB-OCR-029 reconoce el modelo DHL Parcel Connect, lee las cuatro líneas del
destinatario y llega a lectura aceptada. En esa observación: OCR 435 ms,
detector visual 101 ms y repetición de dirección 525 ms. Son métricas de la
observación y su repetición, no una medida completa de tiempo desde apertura.

El usuario pide asignar el paquete a su zona después de confirmar y retirar
Recorrido y DHL preconfigurado de la vista de cámara. El código anterior no
tenía una relación operativa persistida de zonas de carga con localidades.
La zona sintética A de pruebas no se utiliza como asignación real.

## Comportamiento

Antes de la primera captura se configuran nombres de zona y combinaciones de
país, CP y localidad de la referencia postal. Una combinación pertenece a una
sola zona; los solapamientos se rechazan sin modificar la configuración previa.
Una zona puede tener varias combinaciones. Se admite dejar sin cobertura una
zona existente para reorganizarla, conservando sus paquetes anteriores.

Una lectura se admite automáticamente cuando tiene dirección confirmada en
dos capturas, destinatario leído, localidad resuelta y marca visible repetida
sin conflicto. Se exige una combinación cubierta por una zona guardada. No se
infiere una zona del operador ni se elige una por defecto. Una localidad dudosa,
ausente, sin cobertura o pendiente de revisión no genera un paquete asignado.
Barrio y provincia siguen siendo opcionales. La cobertura actual es por CP y
localidad: no se delimitan polígonos de barrios ni divisiones por portales.

El guardado y la asignación se hacen en una transacción local. Después se lee
el contador persistido y se emite el aviso: confirmación durante 2 segundos y
zona durante 5 segundos. La cámara puede procesar el siguiente paquete mientras
se muestra ese aviso. El contador y la zona no se anuncian antes de confirmar
el guardado. Los errores de almacenamiento conservan el intento para reintento.

La misma dirección, destinatario y localidad no identifican inequívocamente
un paquete físico. Por eso cada admisión tiene un identificador interno y los
intentos repetidos son idempotentes. Mantener la etiqueta delante de la cámara
no añade otro registro. Si hay otro paquete con los mismos datos, la acción
«Registrar otro paquete con estos datos» permite añadirlo expresamente tras
otra lectura confirmada. Un código externo de envío sigue pendiente.

## Datos y navegación

Se añade CaptureAssignmentDatabase, esquema 1, archivo local
riderbiz_capture_assignments_v1: zonas, coberturas, cargas y paquetes capturados.
Guarda campos seleccionados, localidad, marca visible, zona y fecha, sin
fotografías ni transcripciones completas OCR. La referencia interna no se
presenta como código de seguimiento. La marca visible no confirma al
transportista de última milla. No se generan entregas ni apuntes contables.

No cambian el esquema 5 de RiderBizDatabase ni la base postal ni las rutas
aceptadas. La nueva carga reinicia su contador, conserva las anteriores y
rechaza escrituras tardías en la carga cerrada. Cambiar la cobertura o renombrar
una zona no reescribe los datos de los paquetes ya guardados.

En la captura desaparecen las filas de Recorrido y DHL preconfigurado. Un menú
de ajustes permite gestionar zonas, localidades habituales, modelos de etiqueta,
paquetes asignados y nueva carga. La identificación de marca es automática.
El contador y el control circular de iluminación permanecen visibles. La
revisión es accesible sin ser un paso obligatorio de cada guardado.

## Verificación

Se añaden 23 pruebas de lógica y SQLite nativo: asignación y recuperación,
ausencia de zona, solapamientos, CP 31600 frente a 31610, datos inválidos,
idempotencia, dos llamadas simultáneas, segundo paquete igual explícito,
campos opcionales, carga nueva, edición de cobertura, persistencia tras cierre,
dos capturas independientes, fallos de escritura, fallo después de commit y
reintentos con conservación de la decisión del usuario. El banco completo da
571 pruebas superadas y 28 omitidas. Se analiza el código con las dependencias
fijadas y se generan las tablas Drift con la versión instalada del proyecto.

Se añaden tres pruebas Flutter de configuración: primera apertura sin zonas,
guardado de cobertura y solapamiento sin pérdida de selección. Aquí se analiza
su código; el instalador ejecutará estas y toda la suite Flutter en el Mac
antes de abrir la cámara. No se ha ejecutado aquí el motor Flutter ni el nuevo
flujo de asignación en el dispositivo físico.

## Entrega y siguiente bloque

Instalador acumulativo riderbiz_modelos_etiquetas_v8.py, versión RB-OCR-030.
Copia previa, fuentes protegidas, restauración y registros en Escritorio/registros.
La restauración del código no borra registros de paquetes de la nueva base.

El usuario plantea diseñar ahora el uso desde instalación, bienvenida, acceso,
perfil y configuración inicial. Se recomienda hacerlo sobre los módulos ya
validados. Esta revisión deja la asignación preparada para integrarla en ese
flujo, sin implementar todavía cuentas ni sustituir la navegación de main.dart.
