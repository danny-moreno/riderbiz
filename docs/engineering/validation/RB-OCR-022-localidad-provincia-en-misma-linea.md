# RB-OCR-022 · Localidad y provincia en la misma línea

Fecha: 31 de octubre de 2026. Estado: corrección preparada a partir de la captura del Samsung; validación física pendiente tras instalar.

## Evidencia y causa

La captura aportada muestra CP **31610**, calle Ulzama, un ámbito de recorrido con una localidad seleccionada y el resultado OCR **«Vitlava NAvárra»** en el campo de localidad. La referencia propone Villava / Atarrabia, Navarra, y la calle coincide, pero la lectura queda bloqueada como conflicto. El logotipo Amazon ya se detecta y se repite en dos imágenes; la última milla sigue sin confirmar, correctamente.

Se reprodujo el bloqueo con la misma combinación de CP y error OCR. El fallo está en la comparación postal: se estaba comparando el texto completo de localidad y provincia con el nombre de la localidad. La longitud y los caracteres adicionales de «Navarra» impedían aplicar la tolerancia limitada al error «Vitlava».

## Corrección

Para cada candidato del CP se reconoce un único sufijo de provincia que coincida exactamente, después de normalizar mayúsculas, tildes y puntuación, con la provincia o sus alias registrados en esa referencia. Se compara entonces el resto con la localidad y sus alias. Se prueban primero los sufijos más largos y se da prioridad a un nombre oficial de localidad completo, aunque contenga el nombre de una provincia.

Ejemplos admitidos como propuesta para 31610: «Vitlava NAvárra», «Vittava Navarra», «Villava (Navarra)», «Atarrabia Nafarroa» y «Villava Comunidad Foral de Navarra». El resultado mostrado debe ser **Villava / Atarrabia**, municipio de referencia Villava / Atarrabia y provincia Navarra.

El OCR original no se modifica. Solo cambian los campos propuestos por la referencia. No se permite corregir un CP por similitud ni deducir la provincia de su prefijo. Tampoco se considera validado el número de portal por coincidir la calle.

La misma separación se aplica a la evidencia exacta antes de filtrar por recorrido o calle. Así, un recorrido restringido o una calle coincidente no ocultan una localidad exacta diferente dentro de un CP compartido.

## Límites conservados

- «Burlada Navarra» o «Huarte Navarra» con 31610 siguen siendo conflictos.
- «Vitlava Madrid» y una provincia mal leída como «Nabarra» no se descartan ni corrigen por intuición: siguen pendientes de revisión.
- No se eliminan palabras intermedias, una provincia antepuesta, texto adicional ni sufijos repetidos.
- Un CP compartido no se resuelve usando únicamente una localidad aproximada o una provincia. Se conserva la necesidad de evidencia suficiente.
- Se mantienen las asociaciones cuestionadas de Burlada y todos los metadatos de la tabla de Drive.
- La propuesta postal no añade votos: siguen siendo necesarias dos lecturas válidas de imágenes diferentes para confirmar la dirección.

La base postal y los perfiles del teléfono no cambian de versión ni se reinician: se usa la misma referencia existente en SQLite y la selección guardada.

## Instalación

Requiere RB-OCR-021 con la configuración persistente ya instalada. Descargar `riderbiz_ocr_localidad_provincia_v1.py` en Descargas y ejecutar desde mobile:

```sh
cd "$HOME/Developer/riderbiz/apps/mobile"
python3 "$HOME/Downloads/riderbiz_ocr_localidad_provincia_v1.py" --run
```

El instalador conserva cambios desconocidos y crea una copia previa. Modifica el comparador postal, añade la prueba de regresión y este documento. No modifica las tablas ni los archivos de datos del teléfono. Imprime el comando para restaurar las fuentes con `--restore RUTA_COPIA`.

Antes de abrir la cámara ejecuta formato, análisis y toda la suite Flutter. `--check` realiza las comprobaciones sin cámara; `--run-base` conserva el control 720. Todos los registros se guardan en **Escritorio/registros**: `riderbiz_localidad_provincia_1080.txt`, `riderbiz_localidad_provincia_control_720.txt` o `riderbiz_localidad_provincia_validacion.txt`. Se conserva `--organize-logs` para trasladar registros anteriores sin sobrescribir nombres existentes.

## Verificación

El archivo nuevo contiene **22 pruebas de regresión**, con destinatario y numeración de portal sintéticos. Diez fallaban antes del cambio, incluido el caso de la captura. Después pasan las 22, incluida la consulta de una referencia recuperada desde SQLite y del ámbito guardado.

La ejecución de regresiones del proyecto en el arnés sin motor Flutter supera **449 pruebas Dart** y conserva **28 omisiones** por sus condiciones existentes. Se utiliza el mismo arnés documentado en RB-OCR-021, con motor SQLite nativo y sustitución de la fábrica Flutter por ejecutores explícitos de prueba. Esto no equivale a una ejecución de widgets o de ML Kit en Android.

El análisis estático se verifica contra los módulos del proyecto y las APIs de Flutter. El instalador ejecutará en el Mac el análisis y las pruebas Flutter reales, incluidas las de widgets, antes de abrir la cámara. Queda comprobar físicamente que la misma etiqueta ya muestra la localidad y provincia propuestas y que una siguiente imagen válida permite confirmar la dirección. No se anuncia una mejora de milisegundos sin esa medición.
