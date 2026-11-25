# RB-OPERADOR-035 · Añadir operador desde Preparación de jornada

Alcance aprobado: insertar solamente el bloque «Añadir operador», debajo de
«Lectura de paquetes», con el icono de furgoneta y símbolo + aprobado. Se conserva
la distribución actual de los contadores, ingresos, zonas de carga, acción de
preparar ruta, accesos inferiores y Minimizar. No se incorpora el rediseño de
Preparación de jornada mostrado en las propuestas visuales.

El bloque abre un formulario dentro del navegador actual de la jornada. Solicita
nombre del operador, vigencia (Solo hoy, Por días, Definitivo), precio por entrega
y precio por recogida. Por días incluye el día actual; Solo hoy termina a la
medianoche local siguiente, de forma exclusiva. Se usan días de calendario, sin
suponer que un día siempre dura 24 horas. Se admiten entre 1 y 3650 días. Las
tarifas se registran en céntimos exactos: entrega mayor que cero, recogida desde
cero, ambos obligatorios y con un máximo de dos decimales.

La configuración se guarda en la base existente de operadores y tarifas, en una
transacción. La vigencia temporal utiliza validUntil de la tarifa existente: el
operador conserva su identidad histórica, pero deja de tener una tarifa vigente
al vencer el periodo. No se elimina ningún operador ni precio histórico. Los
servicios ya contabilizados conservan sus snapshots; el módulo de contabilidad
sigue aplicando la tarifa de entrega o recogida al operador asignado al servicio.
El alta no deduce ni cambia el operador de paquetes leídos a partir del logotipo.

Un contrato vigente del mismo nombre se rechaza con un mensaje, incluyendo
variaciones de mayúsculas y espacios. Un operador activo cuyo contrato ha
caducado puede reutilizarse con una nueva versión; no se extiende la tarifa
anterior para cubrir el intervalo sin contrato. No se reactiva automáticamente
un operador desactivado. Un reintento del mismo guardado no duplica registros.
Cancelar no escribe datos. Los errores de almacenamiento conservan el formulario.

Se mantienen sin cambios las fuentes del lector, incluidos el encuadre guiado y
la corrección de análisis estático v34.1. Las otras mejoras de lectura aprobadas
permanecen fuera de este paquete: no se anuncian como implementadas.

Validación incluida: vigencia temporal, precios independientes, guardado atómico,
reintentos, duplicados, renovación tras caducidad, conservación de importes
históricos, formulario con texto ampliado, navegación y Minimizar. El instalador
ejecuta flutter analyze y las pruebas completas antes de compilar e instalar.
La ejecución Flutter y la comprobación física corresponden al Mac y Samsung;
no hay SDK Flutter ni dispositivo Android disponibles en el entorno de creación.
