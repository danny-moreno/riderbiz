# RB-OCR-002 - Extraccion de muestras sinteticas con formato GLS

## Estado

VALIDADO en Android con las dos muestras sinteticas el 2026-10-26.

## Procedencia

La distribucion se inspira en la evidencia EV-012_GLS_Etiqueta_2026-08-19.jpg
y su analisis RES-2026-004, conservados en Drive. La fotografia original no
se incorpora al codigo, a los fixtures ni al PDF de prueba.

RiderBiz_GLS_etiquetas_sinteticas_v1.pdf contiene dos reconstrucciones con
referencias SYN-000003 y SYN-000004. Todos los datos de destinatario, remitente,
referencias y clasificacion se han creado ficticiamente. No contienen codigos
de barras ni QR. CP 00000 no es un codigo postal validado. Z00 no tiene un
significado operativo. No son etiquetas oficiales ni aptas para envios.

Los dos archivos test/fixtures/label_ocr/gls_synthetic_*.txt provienen de la
extraccion textual de ese PDF generado; no proceden de reconocimiento de camara.

## Alcance

- Se conserva la plantilla ALFA/BETA y se agrega un perfil sintetico GLS.
- El operador se resuelve con OperatorIdentifier y el ID de prueba OP-SYN-GLS.
- Solo se estructuran operador, referencia, destinatario, direccion, unidad
  opcional, codigo postal, localidad y pais de estas muestras controladas.
- Remitente, zona de clasificacion, servicio y referencias auxiliares no
  completan datos ausentes del destinatario.
- Duplicados ambiguos, campos necesarios ausentes y CP distinto de 00000
  impiden la confirmacion automatica.
- No se infiere un dato ausente a partir de la referencia SYN ni del numero
  de pagina. El orden de enumeracion de bloques de texto puede variar.
- Se mantienen dos lecturas completas coincidentes, aviso de 800 ms,
  deduplicacion del lote en memoria y captura sin pulsaciones por etiqueta.

Esto no reconoce etiquetas GLS arbitrarias: exige el marcador de prueba y
patrones de valores ficticios. No es una barrera de privacidad para documentos
reales ni mide la precision de ML Kit. El reconocimiento sigue sujeto a que el
motor conserve las lineas y sus separaciones; no se utiliza geometria de bloques.

El PDF difiere deliberadamente del original: muestra CP y pais explicitos en
el bloque destinatario y usa texto GLS en lugar de reproducir el logotipo.
Una lectura correcta de estas muestras no demuestra cobertura del formato real.

## Procedimiento de validacion

Desde apps/mobile:

```bash
fvm flutter analyze
fvm flutter test test/features/label_ocr --reporter expanded
```

En Android, con ENABLE_SYNTHETIC_OCR=true y la entrada ocr_validation_main.dart:

1. Mostrar unicamente la primera etiqueta: confirmar SYN-000003 sin pulsar.
2. Mantenerla visible: el contador no vuelve a incrementarse.
3. Mostrar la segunda: confirmar SYN-000004 y contador 2.
4. Tapar la direccion del destinatario: no confirmar una lectura nueva
   utilizando la direccion del remitente.

Antes del punto 4, reiniciar la prueba para que la deduplicacion previa no
oculte un fallo de extraccion. Los resultados de esta ejecucion se registran a continuacion.

La compilacion y captura iOS siguen fuera de esta validacion. El fallo previo
de enlace Pods_Runner no queda resuelto por este cambio.


## Resultados confirmados el 2026-10-26

- flutter analyze: sin incidencias.
- Suite OCR: 30 pruebas superadas.
- Dispositivo: Samsung SM-X210 mediante USB.
- SYN-000003 se confirma automaticamente y el contador llega a 1.
- Mantener la misma etiqueta visible no incrementa el contador.
- SYN-000004 se confirma automaticamente y el contador llega a 2.
- Tras reiniciar y tapar la direccion del destinatario, el contador
  permanece en 0; la direccion del remitente no la sustituye.

Resultados fisicos confirmados por el usuario. Alcance limitado a estas
dos muestras ficticias. No acredita etiquetas reales ni compatibilidad iOS.
