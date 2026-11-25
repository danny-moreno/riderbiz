# RB-VEH-001 · Plano personalizable de carga

Verificación: 3 de noviembre de 2026. Actualización: v13 / RB-UI-012.

## Referencia elegida

Ford Transit Custom L2H1, furgón con mampara y suelo de carga convencional.
Se elige como referencia de una familia utilizada en paquetería; no se afirma
que sea el modelo con mayor parque de reparto en España. Las ventas de vehículos
comerciales incluyen actividades distintas de la última milla.

DHL documenta en julio de 2025 una incorporación de 2.400 E-Transit y E-Transit
Custom en Alemania y 4.900 furgonetas Ford Pro eléctricas en esa unidad de negocio.
DHL España documentó 46 E-Transit en abril de 2024. Amazon anunció en junio de
2025 casi 5.000 eSprinter/eVito para cinco países europeos; la fabricación española
de parte de la flota no equivale a despliegue en España. Esta evidencia muestra
diversidad de tamaños y respalda ofrecer referencias alternativas.

## Dimensiones empleadas

| Referencia | Largo útil al suelo | Ancho interior máximo | Ancho entre pasos de rueda |
| --- | ---: | ---: | ---: |
| Ford Transit Custom L1H1 | 2.602 mm | 1.777 mm | 1.392 mm |
| Ford Transit Custom L2H1 | 3.002 mm | 1.777 mm | 1.392 mm |
| Renault Trafic L1H1 | 2.537 mm | 1.662 mm | 1.268 mm |
| Renault Trafic L2H1 | 2.937 mm | 1.662 mm | 1.268 mm |

Los datos Ford corresponden a la ficha técnica europea de junio de 2024. Las
longitudes Renault se contrastan con su página española de medidas; los anchos
con el catálogo oficial. Se excluyen aperturas bajo asientos, doble cabina y
longitudes ampliadas para objetos largos. La altura no interviene en este plano.

El rectángulo de carga respeta la relación ancho/largo de cada referencia. La
silueta exterior, cabina y posición longitudinal de las ruedas son orientativas.
No se presenta una réplica CAD, una cubicación ni una comprobación de pesos.
La persona debe verificar la versión y las medidas reales de su vehículo.

## Comportamiento

- Acceso «Personalizar distribución» visible al entrar, incluso sin zonas previas.
- Selección de modelo, movimiento, dibujo y ajuste de tamaño; flechas y controles
  de ancho/fondo complementan el gesto táctil.
- Letras, números, nombre, color, áreas y objetivo de paquetes editables.
- Propuesta nueva con pasillo orientativo de 450 mm. No es una exigencia legal
  ni un mínimo validado de circulación interior. El usuario aprueba su disposición.
- Recomendación de 20 paquetes; se permite un objetivo superior. No se deduce
  capacidad real a partir del número sin conocer volumen y peso.
- Se puede preparar un plano antes de asociar áreas; para asignación automática
  siguen siendo necesarias las relaciones territoriales.
- Solo «Guardar distribución» persiste el plano y el modelo, en una misma
  transacción local. Cancelar conserva la configuración anterior. Un error de
  persistencia revierte los datos guardados y mantiene el borrador para reintentar.
- Las zonas guardadas conservan sus coordenadas normalizadas; no se sustituyen
  por la propuesta inicial. La simulación continúa utilizando su almacén separado.

## Fuentes primarias

1. Ford, ficha técnica europea Transit Custom, junio 2024:
   https://media.ford.com/content/dam/fordmedia/Europe/documents/productReleases/E-TransitCustom/TransitCustom_specsheet_EU_June2024_EU.pdf
2. Renault España, medidas Trafic Furgón:
   https://empresas.renault.es/comerciales/trafic-furgon/medidas.html
3. Renault España, catálogo con tabla de anchos interiores:
   https://cdn.group.renault.com/ren/es/modelos/trafic-furgon/catalogo/catalogo_trafic.pdf.asset.pdf/5c2cb89bfe.pdf
4. DHL Group, flota Ford de julio de 2025:
   https://group.dhl.com/en/media-relations/press-releases/2025/ford-pro-e-vans-strengthen-the-electric-delivery-fleet.html
5. DHL España, E-Transit, 11 de abril de 2024:
   https://www.dhl.com/es-es/home/prensa/archivo-de-prensa/2024/dhl-express-espana-refuerza-su-altima-milla-sostenible-de-la-mano-de-ford.html
6. Amazon Europa, eSprinter/eVito, 24 de junio de 2025:
   https://www.aboutamazon.eu/news/sustainability/amazon-to-add-nearly-5-000-electric-vans-to-its-network-its-single-largest-deployment-in-europe
