# RB-UI-005 · Tarjeta de paquete en «Paquetes de esta parada»

Fecha: 2026-11-25. Aprobado por Danny en el Samsung SM-G973F (RF8M204LPGA) a las 23:32.
Sin commit: pendiente de que Danny lo pida.

## Problema

La tarjeta de cada paquete mostraba primero «Portal 7 · 10 · Correos Express · elegido»
y debajo «Entrega · Zona A». Lo que el repartidor necesita primero (qué hacer) quedaba
en segundo lugar, el operador se repetía aunque toda la parada fuera del mismo, y
«elegido» no aporta nada en la puerta. Entrega y recogida no se distinguían de un vistazo.

## Requisito y criterios de aceptación

1. Orden por valor informativo: acción (Entrega / Recogida); portal y piso; zona de la furgoneta.
2. El operador aparece solo si la parada tiene paquetes de más de un operador, arriba a la
   derecha, más grande (19 px, negrita) y alineado con el borde derecho de la tarjeta.
   El origen («(Logisfashion)») y «· elegido» no cuentan como otro operador.
3. «· elegido» no se muestra en la tarjeta de reparto. Sigue guardado y visible en la
   lectura y en los informes.
4. Fondo de la tarjeta por acción, con colores de la paleta v1.1 y sin usar el verde, ámbar
   y azul reservados a Entregado / Pendiente / Otro día. El color nunca es la única señal:
   la palabra y el icono (salida / entrada) siempre acompañan.
5. Contraste de texto WCAG ≥ 4,5:1 en modo claro y oscuro.

## Diseño aprobado (punto intermedio entre las propuestas 1 y 2)

| Acción | Modo | Degradado de fondo | Borde | Franja 4 px | Palabra |
|---|---|---|---|---|---|
| Entrega | Oscuro | #082A4A → #07435E | #00F0F0 70 % | #00F0F0 85 % | #00F0F0 |
| Recogida | Oscuro | #192B37 → #2E4533 | Volt #B9F227 72 % | Volt 85 % | Volt |
| Entrega | Claro | #EBFAF8 → #CDF1ED | #40A49A | #007A6F | #080F27 (icono #007A6F) |
| Recogida | Claro | #F8FEEB → #EBFAC6 | #9AC042 | Volt | #080F27 (icono Midnight) |

En modo claro la palabra va en #080F27 porque #007A6F sobre el tinte quedaba en ~4,4:1, y en
la paleta v1.1 no se usa texto Volt sobre superficies claras. El texto principal queda en
≥ 9:1 en oscuro y ≥ 15:1 en claro.

Maquetas: Drive `RIDERBIZ/cloude/RiderBiz_propuesta_tarjetas_paquete.png` (v1) y
`…_v2.png` (v2). La versión instalada es el punto intermedio que pidió Danny.

## Implementación

- `apps/mobile/lib/features/workspace/parcel_workflow.dart`: `parcelTitle(withOperator:)`,
  `parcelOperator()` (sin «· elegido»), `severalOperators()`, `_ParcelActionSurface`,
  `_ParcelActionLabel` y `ParcelActionCard(showOperator:)`.
- `apps/mobile/lib/features/workspace/workday_screen.dart`: la hoja de la parada calcula
  `severalOperators` al abrirse (las tarjetas no cambian mientras se marcan); la vista
  «Paquetes en tu ubicación» lo calcula con los paquetes presentes.
- Los diálogos de confirmación siguen usando `parcelTitle` completo.

## Pruebas

- `test/features/workspace/parcel_title_test.dart`: operador oculto, `severalOperators`,
  `parcelOperator` sin «· elegido».
- `test/features/workspace/parcel_workflow_widget_test.dart`: orden acción → portal → zona
  (320/390 px, claro/oscuro, escala 1 y 2) y operador arriba a la derecha alineado con el
  borde de la tarjeta.
- Batería RB-QA-001 (`tool/regression/run_regression.sh`) superada antes de cada instalación:
  1279 pruebas y 9 etiquetas reales.
- Comprobación física: captura del Samsung en una parada con DHL y Amazon (operador a la derecha).

## Cumplimiento

Solo cambia la presentación. No se recogen, guardan ni muestran datos personales nuevos
(DEC-2026-008: sin nombre del destinatario). La información de la tarjeta se reduce
(se oculta el operador repetido y «elegido»). Accesibilidad: contraste ≥ 4,5:1 y el color
no es la única señal.

## Aprendizaje

- Instalar siempre con el comando completo de dart-define (sin `LOCAL_UI_REVIEW=true` no
  aparece el acceso local) y comprobar antes el motor de rutas (colima, docker-compose,
  `adb reverse` de 3000 y 5000).
- Comprobar la maquetación en una captura real antes de darla por buena: una prueba que
  solo exige «a la derecha de la acción» no detectó que el operador quedaba en el centro.
