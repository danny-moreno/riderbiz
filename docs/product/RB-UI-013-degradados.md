# RB-UI-013 · Degradados Original evolucionada

Solicitud: degradados en los bloques de todas las pantallas. 4 de noviembre de 2026.

Paneles compartidos, tarjetas Material, diálogos, hojas inferiores, acciones y accesos
usan un sistema único. Los paneles neutros combinan su superficie con aqua y un
acento lima suave. Los bloques de color mantienen su primer tono y lo aclaran u
oscurecen en la dirección que favorece el contraste de su texto. El degradado es
estático; no añade controladores de animación ni cálculos asíncronos.

Se aplica al Dashboard, preparación, contabilidad, informes, perfil, ajustes,
tarifas, configuración inicial y bloques compartidos del resto de pantallas.
Los controles de texto conservan su legibilidad y los gráficos conservan sus
series de colores. Los QR, fotos y logotipos utilizan su imagen original.

La vista superior de furgoneta conserva la geometría y el color elegido para cada
zona. Los avisos de lectura conservan identificación, colores semánticos y tiempos.
El panel GPS conserva desenfoque, posición y opacidad 0,8 en todas las paradas del
degradado: 20 % de transparencia. Los botones mantienen estados, acciones y área
táctil; los deshabilitados conservan el aspecto de deshabilitado del tema.

Validación aquí: análisis Dart de los ocho archivos de UI modificados y del nuevo
test de widgets; contraste calculado en 24 combinaciones de superficies/texto,
incluyendo muestras entre paradas. No se dispone de motor Flutter en este entorno;
no se afirman pruebas Flutter ni instalación física completadas para esta revisión.

El instalador repite en el Mac el análisis Flutter y todas las pruebas, incluidos
los nuevos controles de botones, pintado de tarjetas, transición claro/oscuro y
transparencia GPS, antes de compilar e instalar conservando los datos. Las pruebas
de la revisión anterior no se presentan como validación de esta modificación.
