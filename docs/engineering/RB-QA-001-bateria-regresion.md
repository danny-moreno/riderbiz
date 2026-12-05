# RB-QA-001 · Batería de regresión obligatoria antes de cada instalación

- Estado: aprobado por Danny en el hilo del proyecto (22/11/2026, mensaje cmsg_01NWyCGge5rcZj482Kj2hqETCtsN3fRD2z2ERF46crs58q).
- Motivo: varios cambios de optimización rompieron otras funciones (paquete duplicado al releer, operador equivocado, texto erróneo que volvía en «Corrige dirección»). La lectura es una cadena de piezas dependientes: consenso, operador, mapa, duplicados y avisos.

## Reglas
1. Antes de cada instalación se ejecuta `apps/mobile/tool/regression/run_regression.sh`. Si algo falla, no se instala.
2. Un solo cambio por instalación, acompañado de la lista de funciones a las que puede afectar.
3. Tras cada prueba en el teléfono, una tabla con el tiempo de cada etiqueta frente al objetivo (2 s, máximo 4 s; RB-OCR-039) y las regresiones detectadas.

## Qué comprueba la batería
- La suite completa (`fvm flutter test`).
- Las 9 etiquetas reales de Drive «Etiquetas», leídas en el Mac con Vision en una carpeta temporal que se borra al terminar. No se guarda texto de etiquetas en el repositorio. Resultados esperados (operador y dirección por archivo): `tool/regression/real_labels_expected.json`. Test: `test/regression/real_labels_regression_test.dart`.

## Escenarios de flujo y su test
| Escenario | Test |
|---|---|
| Releer la misma etiqueta no crea otro paquete (contador 1, 2, 2) | `capture_assignment_test.dart` (re-read with another name reading or spacing) |
| Etiqueta sin operador visible: se pregunta, nunca se aplica solo | `guided_recipient_test.dart` (chosen operator never applied silently) |
| Operador distinto al elegido | `guided_recipient_test.dart` (Amazon layout votes… other carriers take priority) |
| Calle sin nombre: «Corrige dirección» vacío, sin propuestas arrastradas | `street_review_rule_test.dart` |
| Calle que el mapa no conoce: corrección durante la lectura | `street_review_rule_test.dart`, `stop_candidates_cartociudad_test.dart` |
| Autocompletado: nunca vuelve el texto borrado | `street_review_rule_test.dart` (text the rider deleted…) |
| Coincidencias sin duplicados | `stop_candidates_cartociudad_test.dart` |
| Relación de operadores «Operador (Origen)» | `operators_catalog_sync_test.dart` |
| Abreviaturas de número «nº», «n°», «n» | `real_label_layouts_test.dart` |
| Operador con «Tarifa pendiente»: se puede abrir y recibe su primera tarifa | `operator_rates_test.dart` |
| Lectura verificada por el mapa: se guarda con la dirección verificada y el operador actual | `street_review_rule_test.dart` |
| Dos paquetes de GLS para la misma dirección: se distinguen por su número GLS; sin número, se pregunta «¿Es otro paquete?» | `real_label_layouts_test.dart`, `capture_assignment_test.dart` |
| Regla E: calle con 1-2 letras mal y margen; nunca sin margen ni con nombre repetido | `street_rule_e_test.dart`, `stop_not_found_test.dart` |
| «Preparar ruta» sin motor de rutas: aviso y reparto por ubicación, nunca se queda parado | `parcel_workflow_widget_test.dart` |
| Paquetes de un mismo portal en un solo bloque de parada; operador en lugar del ID interno | `street_rule_e_test.dart` (canonicalStopStreet), `parcel_workflow_widget_test.dart` |
| Pendientes por calle: un bloque por calle con portales, piso, operador y nº de paquetes | `pending_street_groups_test.dart` |
| Una parada o calle abre todos sus paquetes juntos y la hoja sigue hasta confirmar el último | `parcel_workflow_widget_test.dart`, `pending_street_groups_test.dart` |
| Pantalla de identificación sin burbuja; las de trabajo la mantienen | `access_screen_bubble_test.dart` |
| Parada con paquetes escritos distinto: se ubican todos y la pregunta de optimizar sale sola | `reading_gps_refinement_test.dart` (one stop, one position) |
| «Cuentas» sin aviso de servicios sin tarifa cuando el operador ya tiene tarifa | `later_tariff_test.dart` |
| Acceso a «Operadores y tarifas» desde el dashboard y desde Preparación de jornada | `add_operator_test.dart` |
| Piso dudoso («10» por «1D»): nunca se da por bueno, se avisa al leer y en la parada | `real_label_layouts_test.dart` (doubtfulFloor) |
| Piso dudoso: se elige con un toque al leer («¿10 o 1D?») | `real_label_layouts_test.dart` (streetWithFloor) |
| ID de parada fijo (RB-RUTA-040 P1): no cambia al reordenar, corregir o deshacer; mismo destino 8212/9957 comparte ID con pieza 1 y 2; un borrado no libera su número | `stop_code_test.dart` |
| Hueco y voz al leer (RB-RUTA-040 P2): el ID reservado al leer es el que queda en la jornada; hueco según el dibujo de la zona; la voz solo dice ID y hueco | `load_announcement_test.dart` |
| Entregar todo un portal (RB-RUTA-040 P3): solo paquetes pendientes del mismo portal; una escritura; si uno falla no se guarda ninguno; cada paquete conserva su operador | `deliver_stop_test.dart` |
| Cierre de jornada en una ventana (RB-RUTA-040 P4): devolver pendientes al operador y cerrar en 2 toques; nunca se marca nada como entregado por defecto; si uno no se puede devolver, no se devuelve ninguno; «Revisar uno a uno» se conserva | `workday_closure_two_taps_test.dart`, `workday_closure_widget_test.dart`, `parcel_workflow_widget_test.dart` |
| Sin motor de rutas: el móvil propone un orden aproximado (línea recta + 2-opt) marcado como aproximado, respeta paradas fijadas y urgentes, y no se guarda hasta aceptar | `local_approximate_route_adapter_test.dart`, `ocr_route_bridge_test.dart` (engine unreachable) |
| Enfoque: reenfoque automático y al tocar; nunca bloquea la lectura | prueba en el teléfono (`REAL_OCR_REFOCUS` en el registro) |
| Nombre del destinatario: nunca se guarda ni se muestra; se borra lo antiguo | `recipient_name_erasure_test.dart` |
