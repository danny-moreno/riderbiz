# RB-OCR-020 · Tabla postal de Drive, OCR y recorridos

Fecha: 31 de octubre de 2026. Estado: integración preparada para instalar y validar en el proyecto Flutter del Mac. No se ha modificado una base de datos de producción ni abierto la cámara desde este entorno.

## Decisión y resultado

Se utiliza la tabla existente en **RIDERBIZ > 05_DATA_AI > Navarra_Codigos_Postales_Oficiales** como fuente de la referencia postal de esta prueba. Sustituye el catálogo activo de un solo CP de RB-OCR-019. El catálogo intermedio de CartoCiudad no se distribuye como fuente de esta versión.

Carpeta: https://drive.google.com/drive/folders/1C71NrDk9E9RcvFBso5lVfn35HueOzrOv

La importación conserva **264 códigos postales, 979 relaciones CP–localidad y 181.176 portales agrupados**. El origen contiene 181.185 portales; nueve quedaron excluidos por CP inválido o referencias sin resolver según su control de calidad. Hay **140 CP con varias localidades**. No se transforma la relación CP–localidad en una relación uno a uno.

Fuente: Gobierno de Navarra — Gestor de Direcciones Postales. Licencia CC BY 4.0. Descarga declarada por el archivo: 2026-10-31T11:47:47.944873+00:00. Esa fecha no certifica la revisión individual de cada registro ni la delimitación de un área postal.

## Archivos y base de datos

La carpeta `apps/mobile/tool/data/postal_navarra/` contiene:

- JSON y CSV originales, sin cambios, el LEEME de origen y su control de calidad.
- `riderbiz_postal_navarra.sqlite3`: base SQLite normalizada, esquema 1.
- `riderbiz_postal_navarra.sql`: esquema y carga reproducible para una **base de referencia nueva**; no es una migración para ejecutar sobre tablas de producción existentes.
- `manifest.json`: versión, atribución, hashes, identificadores Drive e incidencias de revisión.

Tablas: `dataset`, `municipality`, `locality`, `postal_locality` y `street`. La clave de consulta es país + CP; la relación añade el identificador GDP de localidad. Los identificadores GDP se conservan como tales, sin denominarlos códigos INE. Los CP se guardan como texto de cinco cifras. Se conservan nombres castellanos y vascos; los alias de búsqueda incluyen ambas partes de los nombres bilingües. La provincia procede de la relación administrativa de la tabla, no de asumir que todos los CP empiezan por 31.

El módulo `postal_navarra_catalog.dart` contiene una representación comprimida derivada de los mismos datos. Es la representación que consulta la pantalla de prueba sin conexión y sin añadir un plugin SQLite al proyecto desconocido. Las pruebas comparan las 979 relaciones y las calles de esa representación con la base SQLite. La descompresión y el índice se inicializan una vez. No se solicita una API para cada etiqueta.

`apps/mobile/tool/import_drive_postal.py` permite reconstruir la referencia usando los archivos descargados de Drive:

```sh
python3 apps/mobile/tool/import_drive_postal.py CARPETA_CON_JSON_CSV_ZIP RAIZ_RIDERBIZ
```

El importador verifica los hashes de esta versión, compara CSV y JSON y valida los cinco CSV oficiales del ZIP antes de construir. El ZIP original permanece en Drive; no se duplica dentro de la aplicación. Para actualizar la fuente habrá que publicar y verificar una nueva versión del importador. No se ha programado ninguna actualización automática.

## Comportamiento del OCR

| Evidencia | Resultado |
| --- | --- |
| CP `31610`, sin localidad legible | Propuesta Villava / Atarrabia, Navarra, según la única relación de la tabla. |
| CP `31610` y OCR `Vittava` | Corrección propuesta a Villava / Atarrabia. Se conserva el OCR original para revisión. |
| CP compartido, sin más evidencia | Candidatos visibles; no se inventa una localidad. |
| CP compartido y localidad o calle exacta coincidente | Se reduce la lista usando la evidencia disponible. Las calles proceden del ZIP de la misma tabla; no validan un número de portal ni son una fuente postal independiente. |
| Recorrido configurado | Se priorizan sus localidades; se muestra cuántas alternativas quedaron fuera y se permite consultar todas las asociaciones originales. |
| Texto exacto o calle que contradice el recorrido | Conflicto, sin asignación automática. |
| CP sin cobertura | Lectura pendiente de revisión; no se consulta un CP «parecido». |

Provincia no es un campo obligatorio de lectura. Municipio y localidad se mantienen separados. No se deduce un barrio de Pamplona a partir de un CP: esta tabla no aporta límites de barrios ni polígonos postales. Si una población postal coincide con varias administraciones, no se fuerza un municipio sin evidencia suficiente.

La propuesta no confirma por sí sola la dirección, ni acredita el transportista de última milla. Se conserva la confirmación por imágenes diferentes de RB-OCR-019. Esta prueba no registra paquetes ni aumenta contadores.

## Burlada: referencia 31600 e incidencias conservadas

Se toma la corrección del usuario **Burlada/Burlata → 31600** como referencia de revisión. El archivo no se reescribe para ocultar otras asociaciones de portales que contiene:

| CP | Localidad GDP | Portales | Tratamiento añadido |
| --- | --- | ---: | --- |
| 31600 | Burlada / Burlata | 1.053 | Relación principal conservada. |
| 31600 | Huarte / Uharte | 8 | Pendiente de validación postal. |
| 31600 | Pamplona / Iruña | 2 | Pendiente de validación postal. |
| 31620 | Burlada / Burlata | 11 | Pendiente de validación postal. |
| 31621 | Burlada / Burlata | 4 | Pendiente de validación postal. |

Las cuatro relaciones cuestionadas se importan con `requires_review=1`; no autorizan una corrección automática. Con CP 31600 solo, se presenta ambigüedad. Con localidad Burlada coincidente o un recorrido compatible puede proponerse su relación limpia, mostrando que la fuente conserva incidencias. Una lectura que seleccione una relación cuestionada sigue bloqueada para revisión. No se afirma que estos portales definan la delimitación postal oficial.

## Localidades del recorrido

La pantalla de prueba permite buscar y seleccionar localidades y sus municipios de referencia. Sus cambios se aplican a la sesión. Cambiar el ámbito invalida lecturas en curso y votos anteriores; se requieren nuevas imágenes.

Para conservar un perfil entre ejecuciones:

```sh
python3 riderbiz_ocr_tabla_drive_v1.py --route-localities 'Burlada,Villava' --run
```

El perfil se guarda en `apps/mobile/tool/riderbiz_postal_route.json`, con copia previa si cambia. Una cadena vacía elimina el filtro. Se admite `Localidad|Municipio` para nombres repetidos. Nombres o IDs desconocidos se rechazan antes de modificar el código. No se registran los IDs del perfil en los comandos impresos ni en el registro de prueba.

Se ofrecen `initialPostalRoute` y `onPostalRouteChanged` para que el proyecto principal conecte su repositorio de recorridos. **La conexión a la base de datos real de recorridos queda pendiente de disponer del proyecto y su esquema.** No se afirma que se hayan leído las localidades ya configuradas por el usuario. En esta prueba, sin un perfil proporcionado, se consulta toda la referencia.

## Instalación y comprobaciones

Instalador: `riderbiz_ocr_tabla_drive_v1.py`. Admite las revisiones previas reconocidas por RB-OCR-019; conserva cambios desconocidos y archivos ajenos. Antes de escribir, verifica que SQLite coincide con la tabla incorporada. Crea una copia exacta de los archivos afectados y ofrece el comando `--restore RUTA_COPIA`. El perfil personal de recorrido se conserva independientemente al restaurar el código.

```sh
cd "$HOME/Developer/riderbiz/apps/mobile"
python3 "$HOME/Downloads/riderbiz_ocr_tabla_drive_v1.py" --run
```

`--check` instala y comprueba sin cámara; `--run-base` permite el control 720 sin detalle. `--run` mantiene 1080, texto pequeño, logotipos, frames directos, mejora de luma y luz automática. El instalador ejecuta formato, `fvm flutter analyze` y las pruebas de OCR, operadores y referencia postal antes de iniciar la cámara del Samsung RF8M204LPGA. Si falla un análisis o una prueba, no la abre.

El registro de la prueba queda en `Desktop/riderbiz_navarra_rutas_1080.txt`, o en la carpeta mobile si no hay escritorio. No es una base de datos de envíos.

Verificación realizada en este entorno:

- **92 pruebas Dart aprobadas** de los módulos recuperados, con `flutter_test` sustituido por `package:test` únicamente en el arnés local. No se ejecutó el motor Flutter ni ML Kit.
- **7 pruebas de datos aprobadas**: equivalencia con la tabla, referencias, reconstrucción SQL con claves foráneas activas, datos bilingües, incidencias y reconstrucción reproducible desde los originales verificados.
- **21 pruebas del instalador aprobadas**: idempotencia, restauración, conservación de cambios y bases ajenas, perfiles, e interrupción antes de la cámara cuando fallan los controles. FVM se simula en estas pruebas para verificar el orden.
- Análisis estático Dart sin incidencias. Análisis de los módulos de interfaz contra las APIs oficiales de Flutter y cámara sin incidencias; los puertos nativos y auxiliares no recuperados se sustituyeron por dobles locales. Esto no sustituye el análisis del proyecto completo.

**Pendiente en el Mac:** ejecutar el análisis y las pruebas Flutter reales mediante el instalador; medir lecturas con etiquetas físicas y verificar el comportamiento de la cámara. No se anuncia una mejora de milisegundos sin esa medición. El ajuste del destello inicial de exposición sigue pendiente y no forma parte de este cambio.
