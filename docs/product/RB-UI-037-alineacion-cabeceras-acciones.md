# RB-UI-037 — Cabeceras y acciones inferiores uniformes

Solicitud aprobada: igualar la distancia mínima entre las acciones inferiores y
Minimizar en todas las pantallas aplicables; revisar también altura de cabeceras
y tamaño del logo. La referencia inferior es la separación validada en v35.3.

## Acciones inferiores

RiderBizActionSpacing centraliza la regla. El marco ya reserva el área táctil
completa de Minimizar. No se añaden otro margen inferior ni el espacio de sistema
por segunda vez. Se conservan los 48 dp de pulsación del control y los cinco
accesos inferiores, con sus tamaños y posiciones. Sin controles superpuestos.

Equipo y Preparación usan la misma referencia inferior. La regla se extiende al
escáner, revisión de lectura, asignación de zonas, enseñanza de etiquetas,
personalización de espacio, formularios, gastos, cuentas e informes. Las acciones
que ya pertenecen a contenido desplazable conservan esa distribución: se elimina
el margen exterior redundante al final, sin convertirlas en barras fijas nuevas.
Los cuadros de diálogo y hojas modales conservan sus espacios para teclado y
sus botones de cierre. Las vistas sin Minimizar mantienen su seguridad inferior.

## Cabeceras

RiderBizHeader define una barra base de 56 dp con ajuste por texto ampliado.
Todas las AppBar incluidas en el paquete aplican esa medida. El tema central
establece también el valor base para las pantallas heredadas. RiderBizHeaderLogo
unifica el ancho visible del logo en un tercio del ancho de pantalla. La altura
se obtiene de la proporción original 1024:196. El factor de dibujo .65 ya
aprobado se compensa para que el ancho pintado sea exactamente ese tercio;
los recursos corporativos de ambos modos se conservan.

Se conservan títulos, flechas, avisos y controles existentes. Donde había título
sin logo, sigue habiendo título. El logo del inicio animado y de acceso conserva
su finalidad y dimensiones. El progreso contextual de Reparto se mantiene como
banda propia debajo de la barra. El logo de su cabecera dispone de un ancho
suficiente para compartir las mismas dimensiones sin recortarse.

El indicador de revisión del Dashboard se sitúa dentro de la altura existente,
en lugar de añadir una banda de 22 dp. Su etiqueta de verificación se conserva.

## Validación

Comprobaciones nuevas entre Inicio, Jornada y Equipo con ambos temas y texto
normal/ampliado: altura de barra, tamaño del logo, borde inferior de las acciones,
posición estable de Minimizar/navegación y áreas táctiles. Se conserva el resto de
pruebas y se actualiza únicamente la expectativa anterior de barra de Reparto
de 48 a los 56 dp nuevos. El instalador exige el análisis y toda la suite de
Flutter en el Mac antes de compilar e instalar. Aquí no se dispone del SDK.

Se conserva la reparación de arranque v36.3, el icono RB Operativo de ambos temas,
el texto compacto de Añadir operador, todos los datos, tarifas y reglas de OCR.
