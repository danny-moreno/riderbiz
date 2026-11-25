# RB-UI-038 — Cambios aprobados

## Interfaz

- Dashboard: título «Al mando», cuerpo y distribución conservados; campana y Más.
- Logo original con ancho visible de un tercio de pantalla y sin bordes nuevos.
- Icono corporativo RB Operativo v36 en ambos temas, con los mismos recursos.
- Inicio, Jornada, Reparto y Equipo mantienen sus accesos. El quinto lugar es
  Minimizar, solo icono con fondo verde y área táctil de 48 dp.
- Se elimina la franja independiente de Minimizar. Las acciones inferiores usan
  la separación compartida mínima y la navegación reserva el área de sistema.
- Más vertical y contextual; Ajustes se fija al final, tras un separador.

## Lectura y operadores

El selector se muestra en preparación y lectura solo con varios operadores
activos. Un único operador se selecciona automáticamente. La selección se guarda
antes de admitir cada captura; el identificador del intento es el del paquete.
Reintentar o cambiar de operador no modifica asignaciones anteriores. Las marcas
visibles en la etiqueta siguen separadas del operador que ejecuta el servicio.
Las tarifas y los resultados anteriores conservan sus reglas y sus datos.

El lector conserva el recuadro horizontal continuo y la indicación «Encuadra los
datos del destinatario dentro del recuadro». Finalizar lectura pasa al cálculo y
a la decisión. Revisar lectura permanece en Más. Se retira el acceso a modelos
de etiqueta; el motor interno y las validaciones del OCR se conservan.

## Decisión de ruta

El motor calcula una propuesta sin sustituir la ruta aceptada. La hora se deriva
de la salida y las duraciones de viaje y servicio calculadas por el motor.
«Fin de la jornada estimada para hoy: HH:MM» y «¿Deseas optimizar?» presentan
Optimizar y NO optimizar. No se usa una hora fija de ejemplo.

Optimizar valida que la carga siga siendo la misma, guarda y abre el navegador.
Cancelar, fallar o elegir NO optimizar no guarda la propuesta. NO optimizar
activa el reparto por ubicación y conserva la ruta previamente aceptada.
La modalidad se vincula a la carga para recuperarla al volver a Reparto y no
trasladarla a una jornada nueva.

El GPS selecciona la parada pendiente verificada más cercana a menos de 50 m,
con precisión de 50 m o mejor y observación de hasta 30 s. Una ubicación antigua,
imprecisa o un error no permite presentar un paquete como si estuviese allí.
La ubicación nunca cambia estados ni contabiliza ingresos. Entregado/No entregado
usan las confirmaciones y persistencia existentes. El resto queda en el mismo
desplegable de pendientes. No se añade Optimizar resto ni Recalcular ruta.
Pendientes permanece a la izquierda de Más; tocar Siguiente paquete abre detalles.

## Cuentas y funciones conservadas

El gráfico diario utiliza la misma proyección de datos que Cuentas. Ingresos,
gastos y balance se expresan en EUR, sin convertir ni sumar otras monedas.
Las cantidades en otras monedas y los avisos por datos incompletos se conservan.
Los informes, historial y justificantes pasan al menú contextual de Cuentas.
El modo de trabajador no muestra ingresos del negocio ni gastos privados.

Hacer captura mantiene el escáner nativo de documentos y su PDF. Adjuntar PDF,
importe, cuenta, categorías, fecha y notas permanecen. Se conservan los cinco
colores, color personalizado, geometría y campos de las zonas, y las fichas del
equipo con sus datos e iconos corporativos.

## Validación y entrega

Esta sesión no dispone del SDK de Flutter, del proyecto del Mac ni del Samsung.
Aquí se comprueban sintaxis Dart, integridad de recursos y paquete, y operaciones
Python de instalación, repetición, restauración y rechazo de cambios desconocidos.
Las pruebas Dart incluidas deben ejecutarse en el Mac; no se presentan como pasadas.
El instalador exige análisis y todas las pruebas antes de compilar e instalar.
No actualiza dependencias ni modifica Gradle para este cambio de interfaz.

La instalación compara hashes conocidos antes de escribir, crea copia previa y
no sobreescribe modificaciones desconocidas. No borra bases de datos ni reinstala
el teléfono si la validación no termina correctamente. --solo-fuentes aplica las
fuentes con copia previa sin necesitar el Samsung; no confirma análisis ni APK.
