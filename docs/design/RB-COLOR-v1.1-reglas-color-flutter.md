# RiderBiz · Reglas de color para Flutter
Versión 1.1 · 21 de noviembre de 2026 · Aprobada por Danny

Sustituye a la versión 1.0 (6 de noviembre de 2026) para la interfaz Flutter. La v1.0 se conserva como histórico.

Motivo. La interfaz aprobada después de la v1.0 usa superficies propias (azul noche y papel) que no estaban escritas en ninguna norma de color. El 21 de noviembre se aplicó por error la v1.0 y se revirtió. Esta versión deja escrito el diseño aprobado.

Referencias aprobadas
- Copia de seguridad «Copias de seguridad del desarrollo/2026-11-20 · v38.28 · Continuidad con Claude»: tema de la app (riderbiz_palette.dart, «App surfaces from the approved visual reference») y Disenos_y_capturas_01.zip / _02.zip (Dashboard, Cuentas, Preparación, Reparto, Informe y Equipo en claro y oscuro).
- RB-UI-013 a RB-UI-013.3 (degradados, 4 de noviembre de 2026), RB-CUENTAS-028 (diseño validado el 11 de noviembre de 2026), RB-INFORME-027 y RB-UI-038.

1. Paleta corporativa. Midnight #102D33, Volt #B9F227, Aqua #22C8B7, Cloud #F6F8F7 y Graphite #172125 siguen siendo la marca: logotipo, acción primaria e ilustraciones. No cambian.
2. Superficies de la app (sustituye a la regla 4 de la v1.0).
   Claro: fondo papel #FAFAFA, tarjetas #FFFFFF, texto #080F27, texto secundario #4A566D, bordes #BEC7D5, relleno suave #ECF0F6.
   Oscuro: fondo azul noche #030D2C, tarjetas #091739, texto #F7F8FC, texto secundario #C1CBE0, bordes #2F4067, relleno suave #303D56.
   Las tarjetas llevan los degradados suaves de RB-UI-013.3 (Aqua y lima con baja opacidad).
3. Acción primaria. Igual que la v1.0: un CTA dominante por vista, relleno Volt #B9F227 y texto Midnight #102D33 en ambos modos.
4. Economía. Aqua profundo #007A6F en claro y aqua #00F0F0 en oscuro para importes y gráficos.
5. Estados y progreso. Entregadas #137A35 / #71E58A + check; pendientes #946000 / #FFC55A + reloj; otro día #1266A6 / #CFB5FF + calendario. Progreso de ruta #08244E / #E5EBF4 sobre pista #D4DAE4 / #4A5974. Contornos y foco #080F27 en claro y #F7F8FC en oscuro.
6. Lector de etiquetas (pantalla de cámara, siempre oscura). Fondo #141A28, panel #191F2D, filas #292F3D, líneas #444B59, texto secundario #DFE3ED, acento lima #C1F019, acento aqua #21E2DC, aviso #FFB800.
7. Accesibilidad (WCAG, texto normal ≥ 4,5:1). #080F27 sobre #FAFAFA 18,2:1; #4A566D sobre #FAFAFA 7,1:1; #007A6F sobre blanco 5,2:1; #F7F8FC sobre #030D2C 18,0:1; #C1CBE0 sobre #091739 10,8:1; Volt con texto Midnight 10,9:1; lector: #DFE3ED sobre #141A28 13,5:1. Sigue prohibido el texto en Volt o Aqua sobre blanco, papel o Cloud.
8. Implementación. Igual que la v1.0: paleta centralizada en lib/theme/riderbiz_palette.dart y riderbiz_theme.dart, tokens semánticos con ThemeExtension (RiderBizColors), sin HEX duplicados en widgets. Los colores de zonas del usuario y la ilustración de la furgoneta son independientes.
9. Paradas agrupadas a pie (aprobado por Danny el 05-12-2026). Color propio, magenta, que no se usa para nada más: #A3196F en claro (7,2:1 sobre blanco; 6,0:1 sobre las tarjetas aqua claras; 6,3:1 sobre el mapa) y #FF8AD8 en oscuro (8,3:1 sobre #091739; 5,0:1 sobre la tarjeta de entrega oscura). En el mapa, la chincheta del grupo es magenta con un peatón blanco. En la ficha, la etiqueta «Entregas agrupadas» lleva fondo magenta con texto blanco (claro) o #030D2C (oscuro). En las tarjetas, el borde y la franja lateral de los portales agrupados son magenta. El grupo nunca se identifica solo por el color: también lo indican el peatón, el texto y el botón «Desagrupar». Tokens: RiderBizPalette.walkLight, walkDark y walk(context). Evidencias: docs/evidence/RB-UI-paradas-a-pie-2026-12-05/.
