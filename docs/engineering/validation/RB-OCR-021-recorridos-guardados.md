# RB-OCR-021 · Localidades guardadas y consulta postal del OCR

Fecha: 31 de octubre de 2026. Estado: preparado sobre las 153 fuentes aportadas por Danny en `riderbiz_fuentes_postal_20261031_133047_154630.zip`. Instalación y prueba física pendientes en el Mac/Samsung.

## Qué se encontró y qué cambia

El proyecto utiliza Drift 2.34.3 y SQLite. `RiderBizDatabase` tiene esquema 5 y almacena operadores, tarifas, jornadas, paquetes sintéticos, eventos, rutas aceptadas y definiciones de ruta. Estas definiciones contienen paradas, coordenadas y tareas, pero no una configuración de localidades que pueda recuperarse para el OCR. La selección introducida en RB-OCR-020 solo duraba durante la sesión.

Esta versión incorpora una configuración postal persistente compartida por la app y la prueba OCR. La persona selecciona sus localidades, pulsa **Guardar localidades** y esa selección se recupera en aperturas posteriores. No se inventan localidades a partir de las coordenadas de las rutas existentes.

El ámbito es la zona habitual de reparto del dispositivo: puede incluir varias localidades, pero todavía no hay distintos perfiles por usuario, vehículo o ruta diaria. No se asignan barrios de Pamplona a partir de un CP.

## Persistencia local

Se reutiliza el motor Drift/SQLite ya instalado. La base postal compartida se llama `riderbiz_postal_configuration_v1` y tiene esquema 1, con estas tablas:

| Tabla | Contenido |
| --- | --- |
| `postal_reference_versions` | Versión, metadatos, procedencia y número de relaciones de la referencia. |
| `postal_locality_rows` | Las 979 relaciones de país, CP y localidad; nombres, municipio, provincia, alias, calles y marcas de revisión. |
| `postal_area_profiles` | Selección habitual de localidades, versión de referencia y fecha de guardado. |

Las referencias usan la clave compuesta versión + país + CP + identificador GDP. Los CP se mantienen como texto de cinco cifras. Los identificadores GDP no se denominan INE. Se activan claves foráneas en cada conexión.

La referencia se instala en una transacción: se guardan todas sus relaciones o ninguna. Cada nueva apertura del almacén compara el contenido completo y sus metadatos con la referencia distribuida. Una referencia incompleta o modificada causa un error visible; no se sustituye silenciosamente. El índice en memoria utilizado por el OCR se construye leyendo estas filas de SQLite una vez al abrir la pantalla. Cada imagen consulta ese índice, sin red ni una nueva consulta SQL por fotograma.

Se conserva la separación de las bases de escenarios de validación: el esquema 5 de `RiderBizDatabase` no cambia. No se copian ni modifican paquetes, tarifas, jornadas o rutas aceptadas para guardar las localidades habituales. La base postal es común a los puntos de entrada de la misma instalación de la app.

## Fuente y reglas postales

Se reutiliza exactamente la tabla de **RIDERBIZ > 05_DATA_AI > Navarra_Codigos_Postales_Oficiales** integrada en RB-OCR-020: Gobierno de Navarra — Gestor de Direcciones Postales, CC BY 4.0; versión `RB-POSTAL-GDP-DRIVE-20261031-v1`, 264 CP y 979 relaciones. No se descargó otra tabla ni se alteraron los originales de Drive.

Se conservan las cuatro asociaciones pendientes de revisión alrededor de Burlada y la referencia aportada por el usuario, **Burlada/Burlata → 31600**. Las relaciones cuestionadas no autorizan correcciones automáticas. Un CP compartido conserva sus alternativas; el recorrido es contexto, no una certificación postal. La pantalla avisa cuando otras asociaciones quedan fuera de la selección.

Para la etiqueta aportada, CP `31610` y OCR `Vittava` permiten proponer **Villava / Atarrabia, Navarra**, conservando el texto reconocido original. Provincia continúa siendo un dato auxiliar; no se exige reconocerla para que la lectura avance. Sigue siendo una propuesta revisable, con repetición de la lectura en imágenes diferentes.

## Comportamiento de las pantallas

- **Inicio aprobado:** botón «Localidades del recorrido».
- **Pantalla de validación local:** icono de localidad en la barra superior.
- **Prueba OCR:** botón «Localidades del recorrido» sobre la cámara.

Todos consultan y guardan el mismo ámbito habitual. El guardado termina antes de cerrar el selector o activar el nuevo ámbito OCR. Durante el guardado se bloquean cambios y el gesto de volver; si falla, se conserva la configuración anterior y se permite reintentar. Salir del selector sin guardar mantiene la selección previa.

Cambiar el ámbito invalida las lecturas en curso y los votos anteriores: se necesitan imágenes nuevas. Antes de construir la cámara se deben recuperar correctamente tanto la referencia como el perfil. Un perfil ilegible, de otra versión o con IDs desconocidos bloquea la apertura; no amplía el ámbito de forma automática.

El JSON `apps/mobile/tool/riderbiz_postal_route.json`, si existe, se admite únicamente como valor inicial para un dispositivo sin perfil guardado. Una vez creado el perfil del teléfono, sus cambios tienen prioridad; incluso una selección vacía guardada por el usuario prevalece sobre aquel JSON. No se imprimen los IDs del perfil en el comando o registro del instalador. Este cambio no añade sincronización en la nube.

## Instalación

Descargar `riderbiz_ocr_recorridos_guardados_v2.py` en Descargas y ejecutar:

```sh
cd "$HOME/Developer/riderbiz/apps/mobile"
python3 "$HOME/Downloads/riderbiz_ocr_recorridos_guardados_v2.py" --run
```

El instalador reconoce la versión de las fuentes aportadas, crea una copia previa y conserva archivos o cambios desconocidos. Incluye el código generado de Drift, producido con drift_dev 2.34.5; no añade dependencias ni ejecuta una regeneración general del proyecto. Como reproducción técnica del archivo generado se puede usar:

```sh
fvm dart run build_runner build --build-filter=lib/data/local/postal_configuration_database.g.dart
```

`--run` ejecuta formato, `fvm flutter analyze` y **toda la suite `fvm flutter test`** antes de abrir la cámara del Samsung RF8M204LPGA. Si falla un control, no abre la cámara. `--check` realiza esos controles sin cámara; `--run-base` conserva el control 720 sin recuperación de texto pequeño. Se mantienen mejora de luma, frames directos, luz automática y detector visual.

El registro de ejecución se guarda en `Desktop/registros/riderbiz_recorridos_guardados_1080.txt`. La salida de formato, análisis, pruebas y cámara se conserva en esa carpeta; no se utiliza mobile como destino alternativo. La instalación imprime el comando para restaurar las fuentes con `--restore RUTA_COPIA`. Esa restauración no borra la configuración que se haya guardado en el teléfono; el código anterior simplemente deja de usarla. No hay una migración inversa del esquema de entregas, porque no se ha modificado.

## Comprobaciones y límites

- **427 pruebas Dart aprobadas y 28 omitidas por sus condiciones existentes**, en 54 archivos de prueba compatibles con ejecución sin motor Flutter. Incluyen las 13 nuevas pruebas de persistencia postal, además de contabilidad, persistencia de entregas, migraciones existentes y optimización de rutas. No hubo fallos funcionales en esa ejecución final.
- Las 13 nuevas pruebas comprueban importación íntegra e idempotente, reapertura de SQLite en disco, prioridad del perfil del teléfono, selección vacía, IDs inválidos, perfiles corruptos, fallo de guardado, referencia incompleta/modificada, reversión de una importación fallida y el caso Villava.
- El arnés ejecutó Drift 2.34.3 y sqlite3 3.5.2, con SQLite del sistema Linux. Solo sustituyó `flutter_test` por `package:test` y la fábrica Flutter de apertura de bases por un adaptador que obliga a utilizar ejecutores `forTesting`. Las pruebas de SQLite usaron el motor nativo real; no una base simulada.
- Análisis estático de **todos los archivos lib y test** sin incidencias, utilizando las fuentes oficiales de Flutter 3.47.8 y las versiones exactas de los paquetes del `pubspec.lock` aportado. No se cambiaron esas dependencias en el proyecto.
- **17 pruebas Python del instalador aprobadas**: instalación/restauración exacta, idempotencia, reversión tras fallo de escritura, conservación de cambios y rutas enlazadas, protección del catálogo y del motor existente, perfil inicial y orden de análisis/pruebas/cámara. FVM se simula solo para comprobar ese orden.
- Se añadieron cuatro pruebas de widgets para el guardado, el reintento y el bloqueo de la cámara ante una configuración inválida. **No se ejecutaron aquí:** se ejecutarán con el resto de la suite Flutter en el Mac antes de la cámara.

No se ha ejecutado el motor Flutter ni ML Kit ni se ha medido el teléfono desde este entorno. Falta verificar físicamente: guardar Villava y Burlada, cerrar y volver a abrir la app, comprobar la selección recuperada y leer la etiqueta arrugada. La mejora de tiempos de lectura y el ajuste del destello inicial de exposición siguen pendientes de medición/trabajo específico.

## Carpeta de registros · revisión del instalador v2

Por indicación de Danny, todos los registros de texto producidos por este instalador se guardan en **Escritorio/registros** (`~/Desktop/registros`). Se crea la carpeta si falta. Si no se puede escribir allí, la ejecución se detiene antes de abrir la cámara.

La ejecución completa usa `riderbiz_recorridos_guardados_1080.txt`; el control 720 usa `riderbiz_recorridos_guardados_control_720.txt`; la validación sin cámara usa `riderbiz_recorridos_guardados_validacion.txt`. Cada archivo conserva las sesiones anteriores y añade las nuevas.

Para trasladar únicamente registros anteriores de RiderBiz sueltos en el escritorio, sin instalar cambios ni abrir Flutter:

```sh
python3 "$HOME/Downloads/riderbiz_ocr_recorridos_guardados_v2.py" --organize-logs
```

Se trasladan exclusivamente archivos normales de ese escritorio cuyo nombre empiece por `riderbiz_` y termine en `.txt` (sin distinguir mayúsculas). Los enlaces, los demás documentos y el contenido de las subcarpetas se conservan. Si ya existe el nombre en registros, el archivo trasladado recibe un sufijo de fecha y hora; no se reemplaza el anterior. El traslado conserva el contenido y evita dejar una copia parcial. También se realiza al iniciar `--run`, `--run-base` o `--check`.

Esta revisión no cambia ningún archivo Dart ni las reglas del OCR. El instalador admite tanto las fuentes originales aportadas como su revisión RB-OCR-021 anterior. Las nuevas copias previas se identifican como RB-OCR-021-v2; para restaurar una copia creada con v1 debe utilizarse aquel instalador original, disponible en su historial de versiones.
