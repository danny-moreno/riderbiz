# RB-QA-ROUTING-001 · Causas de omisión resueltas

Comprobación: 02/11/2026. Prueba física y copia local del Mac: pendientes.

## Resultado ejecutado

**333 pruebas Flutter superadas, 0 omitidas y 0 fallidas. Análisis sin incidencias.**
Los 28 casos antes omitidos se identifican en la salida estructurada y constan
ejecutados con éxito. Se mantienen sus expectativas originales; no se eliminan
casos ni se sustituyen por respuestas simuladas. Otros 12 tests comprueban los
controles del validador, incluidos falta de servicios, soluciones parciales,
duplicados, salida estructurada y rechazo de una batería con omisiones.

## Causas y corrección

La ejecución anterior no activaba RUN_LOCAL_VROOM y carecía de servicios de rutas
operativos. El nuevo validador prepara o verifica OSRM/VROOM, comprueba una
optimización real de dos tareas y ejecuta toda la batería con:

```text
flutter test --no-pub --machine --concurrency=1 --timeout=2m --dart-define=RUN_LOCAL_VROOM=true
```

No basta con que un puerto esté abierto ni con que Flutter termine con código
cero: exige finalización válida, pruebas ejecutadas y cero fallidas/omitidas.
Si falta Docker, no arranca un motor o falla una comprobación, se detiene sin
abrir la app y guarda el motivo en Escritorio/registros. El progreso se muestra
durante la ejecución. Las omisiones optativas se conservan en los tests para
las ejecuciones rápidas explícitas sin servicios, no para la validación completa.

Compose fija VROOM_LOG en el tmpfs de solicitudes temporales, evitando heredar
/conf del proveedor. La imagen derivada comprueba vroom --version al construirse.
Las referencias de imágenes y los tests de dominio se mantienen. No se cambia
el proveedor de producción, el pubspec ni el lock, ni los datos postales.

## Entorno y límites de esta evidencia

OSRM v26.10.0, VROOM 1.16.0-dev y VROOM Express 0.12.0, con los digests fijados
en el proyecto. Aquí se ejecutaron los binarios ARM64 reales mediante QEMU y
su API local; no un daemon Docker. La preparación Docker/Colima del Mac se
incluye en el validador y debe repetirse allí. No se presenta un problema de
reconstrucción de bibliotecas de este entorno como defecto de la imagen publicada.

El mapa real proviene de Geofabrik Navarra, SHA-256
`710c7771a84319a9f9fae976ae07782ffcf736ed3cd2a6ae1ad2016a2395ded9`.
Para esta ejecución bajo emulación se extrajo el área de los escenarios de
Pamplona: bbox [-1.70, 42.78, -1.59, 42.85], conservando referencias, etiquetas
y 277 relaciones de restricción. Extracto SHA-256
`93fd9efd51d51633fd8414ceba6d5b474d732d913a7224675b21d71d0b0d2f1e`.
La geometría es real y las tareas son sintéticas. No acredita cobertura de
rutas de toda Navarra/España ni valida relaciones postales o restricciones de
acceso de todas las ciudades. © OpenStreetMap contributors, ODbL.

Flutter 3.47.9 y Dart 3.13.7 en esta ejecución; FVM del proyecto fija 3.47.2.
Se reutilizó la resolución de dependencias preparada (--no-pub); el validador
normal resuelve dependencias y usa FVM si está instalado. Ejecutará de nuevo
análisis y todos los tests en el Mac antes de abrir el Samsung si se pide.

## Repetir en el Mac

Con el paquete actualizado descomprimido en Descargas:

```bash
cd "$HOME/Developer/riderbiz/apps/mobile"
python3 "$HOME/Downloads/riderbiz_arranque_v1/instalar.py"
python3 "$HOME/Downloads/riderbiz_arranque_v1/validar.py" --device RF8M204LPGA
```

No modifica el contexto global de Docker. Si los servicios faltan, usa el perfil
Colima riderbiz y Compose; necesita tener Docker/Colima instalados. No reprocesa
un mapa en uso. La primera descarga/procesamiento puede tardar. Sin --device
solo comprueba, sin abrir la app. Mantiene copia previa y restauración de archivos.
