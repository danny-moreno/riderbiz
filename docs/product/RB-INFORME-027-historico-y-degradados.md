# RiderBiz · Informe, histórico y degradados · v27

Decisión: «Jornadas anteriores» sustituye a «Nueva jornada» en el informe.
El inicio de una nueva carga permanece en Preparación de jornada, tras confirmar.
El informe integra actividad, resultado registrado antes de impuestos, gastos e
ingresos por operador y versión de tarifa. Las monedas no se convierten ni suman
entre sí. Un servicio completado sin tarifa se señala y no inventa ingresos.

El histórico abre los cierres guardados, ordenados por fecha. Consultarlos no
recalcula ni modifica sus datos. Conserva el filtrado económico para empleados.
«Copiar CSV» copia el CSV existente al portapapeles, para pegar en una hoja de
cálculo; incluye confirmación y explicación breve en la interfaz.

Los paneles, tarjetas, accesos del Dashboard, diálogos y hojas usan degradados
compartidos de la paleta, con ajustes por tema. No se duplican HEX en widgets.
Se comprueba contraste de los importes y texto sobre los extremos del degradado.
Los colores semánticos de lectura y los colores de zonas del usuario mantienen
su función. La burbuja arrastrable conserva su comportamiento.

## Corrección visual v27.1

El informe reproduce la composición aprobada: resultado destacado, ingresos y
gastos en dos columnas, avisos ámbar, entregas/recogidas simétricas e importes
alineados por operador. Se compactan espacios; con texto ampliado las columnas
se apilan para mantener la lectura. Las monedas permanecen separadas.

«Copiar CSV» ocupa el último lugar del contenido desplazable, después de
«Jornadas anteriores». Se elimina la barra fija de exportación. «Minimizar» usa
una pestaña baja con centro plano y laterales redondeados, sin otra superficie
de fondo, manteniendo su anclaje sobre los cinco accesos. Su área táctil conserva
al menos 48 dp. Las pruebas cubren la nueva forma, centrado, texto ampliado,
permanencia bajo ventanas, columnas de ingresos/gastos y exportación que se
desplaza con el informe. El paquete se identifica como RB-REPORT-027.1.

Validación: integridad de hashes, sintaxis Dart/Python y actualización protegida
desde v26.1 comprobadas en el entorno de preparación. Las pruebas Flutter nuevas
cubren informe, CSV, permisos, histórico, nueva jornada y degradados; no se han
ejecutado aquí al no disponer de Flutter. El instalador las ejecuta en el Mac,
junto con analyze y la suite completa, antes de instalar Android. No hay
confirmación de instalación física hasta obtener el recibo del dispositivo.
