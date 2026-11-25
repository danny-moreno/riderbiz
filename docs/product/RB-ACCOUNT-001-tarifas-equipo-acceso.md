# RB-ACCOUNT-001 · Tarifas, equipo y acceso

> Actualización RB-UI-004 (02/11/2026): los pasos 1–10, el Dashboard y la conexión nativa con el lector v9 ya están implementados para revisión local. Se conectan los servicios reales completados a sus tarifas históricas de entrega/recogida. Los apartados de esta revisión 3 que indicaban ese portado o asiento como pendientes son históricos; el servicio de cuentas, autenticación, cobro y enlace real de empleados sigue pendiente. Ver RB-UI-004-flutter-lector-rutas.md.


Decisión del usuario: 02/11/2026. Ámbito: V1. No cambia precios ni condiciones de los planes.

## Comportamiento aprobado

- Paso 6: por cada operador habitual seleccionado, configurar **precio por entrega** y **precio por recogida**, ambos por paquete. Búsqueda de operador. Editables posteriormente en **Más > Administrar cuenta > Operadores y tarifas**.
- Importes exactos en céntimos, hasta dos decimales. No confundir tarifa desconocida con cero. Entrega conserva el requisito existente de importe positivo; recogida permite cero explícito. La naturaleza fiscal del importe depende del acuerdo/factura: no se inventa IVA de un operador.
- Las modificaciones crean versiones con fecha de vigencia. Conservar las tarifas y snapshots históricos; no recalcular operaciones completadas. Solo una operación efectivamente completada puede generar ingreso: leer, asignar zona o marcar incidencia no lo genera. Una recogida nunca toma por defecto el precio de entrega.
- Completo: **Equipo > Agregar trabajador > lector QR**. Básico: **Unirse al equipo > Generar mi QR**. El **empleado genera** y el **autónomo escanea**. Después se muestra la identidad verificada por el servicio y el autónomo confirma el enlace; mostrar el QR no basta para vincular cuentas.
- El enlace continúa el onboarding del empleado. Básico cuesta **9,99 €/mes, IVA incluido**, a cargo del autónomo, **sin prueba gratuita**. El QR/enlace no autoriza por sí solo un cargo.
- Acceso: **contraseña y huella digital**, con autenticación al abrir RiderBiz y gestión en **Administrar cuenta**. La huella es opcional según compatibilidad; la contraseña permite acceso/recuperación. Se eliminan del alcance facial y patrón.

## Implementación disponible en este cambio

Flutter incorpora editor persistente de ambas tarifas, entrada desde Más, presentación de cuenta Completo/Básico, pantalla de QR del empleado, lector QR del autónomo y confirmación. El componente de tarifas se puede reutilizar en el paso 6. El esquema Drift pasa de 5 a 6 con pickup_unit_price_minor nullable; las tarifas antiguas quedan sin precio de recogida hasta configurarlo. Las migraciones desde 1–5 se comprueban conservando datos. El cálculo de entregas existente conserva sus snapshots.

El navegador incorpora la referencia del paso 6, Administrar cuenta, las dos direcciones del flujo QR y una pantalla de acceso de demostración al abrir. No solicita contraseñas reales ni realiza biometría. Todos sus importes y enlaces son de ejemplo.

## Pendientes reales; no presentar como funciones conectadas

1. El repositorio nativo aún contiene el Dashboard/jornada de validación y no el onboarding completo de 10 pasos aprobado en navegador. Conectar el componente de tarifas al paso 6 al portar ese flujo, conservando progreso y selecciones.
2. No hay servicio de identidad/cuentas configurado en el proyecto ejecutado. La autenticación al abrir Flutter **no está implementada ni validada**. El aviso visible es un recordatorio, no una protección. No se guardan contraseñas en preferencias o SQLite ni se simula desbloqueo biométrico exitoso.
3. TeamPairingGateway está listo para ser conectado, pero el gateway real no está configurado. Por defecto el cliente informa que el servicio falta, no fabrica tickets ni vínculos. Los tests usan fixtures identificadas, no dos cuentas reales. Antes de habilitar cuentas reales, implementar emisión/consulta/consumo atómico en servidor y comprobar permisos/aislamiento.
4. El ciclo nativo de recogidas y sus asientos debe conectarse con su tarifa independiente; la jornada nativa existente solo registra entregas sintéticas. Configurar el precio no significa que una recogida ya se facture o aparezca en un informe fiscal.
5. Verificar con dos dispositivos y cuentas reales, incluida caducidad/reutilización del QR, permisos de cámara y ausencia de cobros automáticos. Validar contraseña/recuperación/huella y bloqueo al abrir en dispositivos reales antes de producción.

## Contrato del enlace QR

Formato: riderbiz://team/join?v=1&ticket=TOKEN_OPACO. Sin nombre, email, contraseña, rol ni datos de facturación en el QR. Ticket impredecible emitido por servidor, TTL máximo 5 minutos, único uso y revocable. El cliente rechaza versiones no soportadas, parámetros extra/duplicados y tokens mal formados.

El servidor autentica ambas sesiones, verifica que quien emite es empleado y quien acepta tiene permiso en la organización destino. Resuelve identidad y organización desde la sesión; no confía en roles/tenant del cliente. La confirmación consume el ticket atómicamente, rechaza expiración/replay y audita el vínculo. No modifica el plan ni cobra. Debe definir el consentimiento/estado de solicitud de ambos participantes y permitir desvinculación sin borrar su historial.

## Cambio de decisión sobre acceso

La petición actual sustituye el método de acceso principal por email OTP definido en ADR-006 para el flujo de producto V1: ahora se solicita contraseña y huella. Se conserva la decisión de proveedor administrado, aislamiento por pertenencia y almacenamiento seguro de tokens. La aplicación no implementará un proveedor propio de contraseñas. La compatibilidad biométrica debe verificarse: un mecanismo genérico del dispositivo que permita rostro, PIN o patrón no cumple por sí solo el requisito de huella.
