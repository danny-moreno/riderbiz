# RB-ICON-036 — RB Operativo

Se sustituye la iconografía de camión/furgoneta por el PNG aprobado en Drive:
RiderBiz_TruckIcon_RB_Operativo_APPROVED.png. El archivo se incorpora idéntico,
sin recolorear, redibujar, rotar, recortar ni alterar sus proporciones.

RiderBizTruckIcon es el componente único. Los menús basados en IconData usan
RiderBizIcon, que conserva todos los demás símbolos. Los componentes antiguos
de operador y equipo conservan su espacio y delegan en el original aprobado.

Cobertura: inicio animado, alta inicial, accesos del Dashboard, Más, preparación,
añadir operador, equipo, cuentas, informe de jornada y distintivo de zona del
paquete. Se conservan las dimensiones de los espacios, las acciones y los textos.
El plano interactivo de zonas de carga sigue siendo un plano, no un icono.

Se mantienen los dos ajustes validados en v35.3. Sin cambios de OCR, navegación,
datos, tarifas, contabilidad o comportamiento de Minimizar.

El instalador conserva copia de seguridad, control de fuentes conocidas,
análisis estático y suite completa antes de compilar e instalar en Android.
Flutter y la validación física se ejecutan en el Mac y el Samsung del usuario.


## v36.2 — Variante clara aprobada

El modo claro usa la variante «Modo claro» de la lámina de aprobación en Drive.
No existe un PNG claro independiente en la carpeta consultada. Se incorpora la
lámina original sin alterarla y el componente muestra únicamente el área del
icono claro, sin texto ni marco, con ajuste proporcional al espacio existente.
El contorno es oscuro y el fondo claro, como en la referencia aprobada.

La selección depende del tema efectivo de cada pantalla y se actualiza al cambiar
de apariencia, incluido el modo sistema. El modo oscuro conserva el PNG original
idéntico. La lista constante de IconData de v36.1 se conserva.

El área clara de la lámina tiene resolución limitada: 118 × 77 px. Se utiliza
sin redibujar. Un futuro original independiente de mayor resolución podrá
sustituir esta referencia sin cambiar su forma ni la selección por tema.
