# RB-UI-004 · Flutter nativo, lector RB-OCR-031 y rutas

Estado: integración local para revisión en Android; no publicación ni cuenta de producción. Fecha de documentación: 02/11/2026.

## Qué se incorpora

La entrada principal abre la interfaz nativa aprobada. Configuración inicial 1–10, selección de actividad, operadores y tarifas independientes de entrega/recogida, territorio, distribución de furgoneta, suscripción informativa y resumen conducen a la transición y al Dashboard. La foto de perfil está centrada sobre los datos, el inicio de jornada permanece fijo debajo y la variante Completo permite reordenar sus módulos y cambiar accesos. Perfil, gastos, balances y exportación CSV usan datos locales persistidos; se elimina la navegación principal a pantallas genéricas «pendientes».

Identidad: Midnight #102D33, Volt #B9F227, Aqua #22C8B7, Cloud #F6F8F7, Graphite #172125; Poppins y logotipo original sobre blanco. La reducción de movimiento y las preferencias visuales se aplican desde Configuración. Se mantiene el panel anterior solo como herramientas de validación en Más.

## Lector recuperado

Se recuperan las fuentes aportadas por Danny en riderbiz_fuentes_postal_20261031_133047_154630.zip, las capas de recorridos guardados v2 y localidad/provincia, y el PAYLOAD completo del instalador riderbiz_modelos_etiquetas_v9.py, RB-OCR-031. Los instaladores se analizan como datos; no se ejecutan. Se conserva la corrección de la recarga de lista de zonas sin devolver Future desde setState.

La cámara real, ML Kit, mejora de luminancia, luz automática por defecto, texto pequeño, identificación visual y los modelos enseñados del bloque destinatario DHL son los originales de esa v9. Se añaden el acceso desde Lectura de paquetes y Finalizar lectura. Las bases originales de modelos, configuración postal y asignaciones no se borran. Las capturas confirmadas se importan por ID de manera idempotente; repetir la importación conserva estados y coordenadas. La marca visible no se convierte automáticamente en operador de facturación.

La distribución ya guardada en el lector tiene prioridad. Solo se proponen zonas nuevas mediante coincidencias inequívocas de municipio y CP del catálogo recuperado; barrios nacionales candidatos no certifican fronteras. Enseñar modelos a los demás operadores sigue siendo trabajo pendiente.

## Jornada y motor de rutas

Finalizar lectura enlaza la carga real al gestor ya desarrollado, LockedRouteOptimizationAdapter con VROOM y OSRM. Se valida la cobertura de todas las paradas antes de aceptar y persistir el resultado. Errores, cancelación y respuestas parciales conservan la última ruta aceptada. Los mapas muestran trazado viario OSRM y teselas OpenStreetMap con atribución. En el Samsung de pruebas se conectan los servicios locales del Mac mediante adb reverse; no es un servicio productivo desplegado.

Una dirección OCR no contiene coordenadas. Hasta conectar un geocodificador fiable, la preparación permite ubicar y confirmar cada dirección en el mapa. No se usa el centro del CP como dirección del paquete. El cálculo exige coordenadas verificadas. La navegación muestra posición y ruta; no se anuncia navegación giro a giro ni guía por voz.

La simulación explícita contiene 50 paquetes: 40 entregas, 10 recogidas, 4 zonas y 20 paradas ficticias en el área de pruebas. No se mezcla con una carga OCR real ni produce ingresos contables. Cada resultado de entrega/recogida requiere confirmación. Los pendientes permanecen guardados; avanzar no los completa. Las observaciones son optativas y disponen de guardado explícito. La ventana inferior usa superficie al 80 % de opacidad (20 % de transparencia), desenfoque, asa y controles de navegación fuera de ella.

Los ingresos locales se calculan para servicios reales completados con operador de facturación confirmado y una instantánea de la tarifa/version/céntimos/moneda de ese momento. Las tarifas desconocidas se muestran por completar, no como ingreso cero confirmado. Las recogidas usan su tarifa propia. Esto no emite declaraciones fiscales ni acredita la deducibilidad de un gasto.

## Límites y pendientes explícitos

- Las pantallas de cuenta, verificación de correo, contraseña y huella están preparadas en el flujo, pero sus servicios reales no están conectados. La revisión local se habilita exclusivamente con LOCAL_UI_REVIEW=true; no equivale a autenticación.
- El enlace QR entre cuentas conserva su contrato cliente y sus pruebas; requiere servidor de identidades y autorizaciones. No se inventa una vinculación correcta.
- Básico: 9,99 €/mes IVA incluido, sin prueba, pagado por el autónomo. Completo conserva el precio de referencia aprobado. La pantalla no cobra ni activa una suscripción.
- Las relaciones postales nacionales continúan BLOCKED/candidatas o en cuarentena. Las confirmaciones locales no simulan tres repartidores independientes ni certifican límites. No se han cambiado los datos postales con esta integración.
- Las restricciones horarias solo pueden alimentar el cálculo si hay una ventana verificada. No se declara cobertura de restricciones de toda España. Se omiten restricciones por tipo de vehículo conforme a la decisión del usuario.
- Añadir nuevas zonas temporales/permanentes durante la jornada sigue pendiente, según la decisión aprobada.
- Prueba física, rendimiento de cámara, compilación Android y protección efectiva de cuentas deben repetirse en el Mac y el Samsung. Aquí no se ha instalado nada en el dispositivo.

## Conservación e instalación

El paquete exige comprobación completa de fuentes conocidas antes de modificar archivos. Admite la base y revisiones previas documentadas, además de las fuentes OCR recuperadas; los cambios locales no reconocidos detienen la instalación sin escrituras parciales. Hace copia y registros en ~/Desktop/registros. No reemplaza bases de datos del usuario. Restaurar fuentes no rebaja una base de datos que ya haya migrado.
