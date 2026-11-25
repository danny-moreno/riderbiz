# Códigos postales de Navarra para RiderBiz

Fuente: Gobierno de Navarra, Gestor de Direcciones Postales. Licencia CC BY 4.0.
Origen: https://datosabiertos.navarra.es/dataset/direcciones-postales-de-navarra
Descarga UTC: 2026-10-31T11:47:47.944873+00:00
El portal publica actualización semanal los lunes a las 06:00. No se afirma que cada registro haya sido revisado en esta fecha.

## Archivos
- `navarra_cp_localidades_config.csv`: catálogo derivado para configuración, UTF-8 con BOM.
- `navarra_cp_localidades_config.json`: mismo catálogo agrupado por código postal, con procedencia y controles.
- `navarra_datos_fuente_y_preparacion.zip`: cinco CSV originales sin modificar, script reproducible, catálogo derivado y control de calidad.

## Resultado de la extracción
181185 portales originales; 264 códigos postales distintos; 979 relaciones código postal localidad; 9 portales excluidos por CP inválido o referencia no resuelta. Consultar control_calidad.json.

## Configuración del OCR
Conservar CP como texto de cinco dígitos. Buscar una lista de candidatos, nunca asumir CP único por localidad. Resolver con calle, localidad reconocida y zona del usuario; pedir confirmación si persiste ambigüedad. La selección de zona no debe borrar un candidato válido sin avisar.
Los identificadores GDP son locales al origen y no se presentan como códigos INE. No filtrar Navarra por prefijo 31: la pertenencia provincial procede del conjunto administrativo, no del prefijo postal.
El catálogo proviene de portales existentes y puede no incluir códigos especiales sin dirección física; no es una copia certificada de la base completa de Correos ni una delimitación de barrios o polígonos postales.

## Actualización
Volver a descargar los cinco recursos, ejecutar preparar_catalogo.py y revisar hashes, cambios, exclusiones y relaciones ambiguas antes de sustituir la configuración. No se ha creado una actualización automática.
Atribución sugerida: Fuente Gobierno de Navarra — Gestor de Direcciones Postales, CC BY 4.0. Tratamiento y agrupación para RiderBiz.
Estado: datos preparados para integración; no incorporados al código ni activados en producción.

## Incidencia detectada en 31600
El origen asocia 1053 portales a Burlada / Burlata, 8 a Huarte / Uharte y 2 a Pamplona / Iruña bajo el CP 31600. Esto es una relación observada en el callejero, no una validación independiente de la asignación postal de esos diez portales. Conservar para revisión por dirección y contraste con Correos antes de usarlo para autocorrección definitiva. No se ha modificado la fuente para forzar una relación exclusiva.
