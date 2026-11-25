# DEC-2026-009 (APROBADA) · Distinguir paquetes de una misma dirección por su código de paquete

- **Estado:** aprobada por Danny en el hilo del proyecto (23/11/2026). Implementación pendiente; SEUR, DHL e InPost quedan por confirmar con etiquetas reales.
- **Origen:** Danny, hilo del proyecto (23/11/2026, mensaje cmsg_01NWyCGge5rcZj482Kj2hqET4EFXapoEUxFiaZipU4gVF7). RiderBiz solo lee los datos de dirección necesarios para optimizar. Para no confundir dos paquetes de la misma dirección, se lee el código del paquete en todos los operadores, como ya se hace con las 4 cifras de Amazon y el número GLS.
- **Relacionado:** DEC-2026-008 (sin nombre), ADR-003 (retención), RB-RES-LBL-001 v1.0 (modelos oficiales de etiqueta), RB-OCR-039.

## Qué código se lee por operador
Se lee solo un identificador del paquete, nunca datos de la persona. Cuando el formato tiene dígito de control, se valida.

| Operador | Código | Validación | Fuente |
|---|---|---|---|
| Amazon | 4 cifras junto al código 2D (ya aplicado) | dos lecturas iguales | modelo `amazon_model_01` |
| GLS | número en la línea del logo («GLS. 4300…», 11-14 cifras; ya aplicado) | dos lecturas iguales | etiquetas reales; ShipIT 5.1.4 |
| SEUR, DPD (Geopost) | número de seguimiento de 14 cifras + 1 de control | dígito de control | GeoLabel v6.0 p. 11 |
| Correos, CTT y envíos postales | UPU S10: `AA 00000000 9 BB` | módulo 11 de la norma | UPU S10-12 |
| TNT (FedEx) | código de 28 caracteres | dos lecturas iguales | TNT ExpressLabel v1.31 |
| Correos Express | número de expedición «EXP:» de 16 cifras | dos lecturas iguales | etiqueta real (Drive «Etiquetas») |
| Cainiao / Ecoscooting | número «LP» + 14-18 cifras | dos lecturas iguales | etiqueta real |
| DHL, CTT Express, InPost y resto | pendiente de confirmar con etiquetas reales. Mientras tanto, «Otro paquete» con un toque | — | RB-RES-LBL-001 (sin modelo vigente en España) |

## Minimización
- No se guarda el código en claro: solo una huella corta (hash) para comparar dentro de la carga del día. Se borra al cerrar la jornada (ADR-003).
- No aparece en pantallas, informes, CSV ni registros. El diagnóstico solo anota si se leyó el código y si era válido.
- Si no se puede leer el código, la app sigue como ahora: misma dirección y operador, y la pregunta «¿Es otro paquete?».

## Impacto en el flujo
Ninguno visible: la lectura no espera al código. Si se lee, evita la pregunta «¿Es otro paquete?» en paquetes distintos de la misma dirección.

## Implementación (24/11/2026)
Añadido de Danny en el hilo del proyecto (24/11/2026): si el código del paquete no se lee bien, se toma como referencia otra numeración de la etiqueta.
- Orden: GLS (número junto al logo) → UPU S10 con dígito de control (Correos) → Cainiao LP → «ID de bulto» y similares → expedición con número de bulto → otra numeración de referencia (8 a 30 caracteres con al menos 6 cifras; nunca teléfonos, NIF/CIF/NIE ni fechas).
- El código solo cuenta si se lee igual en dos fotogramas seguidos.
- Mismo código que un paquete guardado: «Paquete ya leído», sin pregunta. Código distinto con la misma dirección: otro paquete, sin pregunta. Sin código: ventana «Es otro paquete / Es el mismo».
- Se guarda solo una huella (FNV-1a de 64 bits, 16 caracteres) con el tipo de código. Se borra al cerrar la carga, y las claves en claro de versiones anteriores se borran al abrir la app (`purgePieceKeys`).
- Batería: `piece_keys_regression_test.dart` comprueba que las 9 etiquetas reales tienen código y que no se repite ninguno. Tests: `package_code_test.dart`.
- Pendiente: medir en el móvil la estabilidad del código entre fotogramas; SEUR, DHL e InPost usan de momento la otra numeración de referencia.

## Ampliación y pruebas del 24/11/2026
Pruebas de Danny en el Samsung con etiquetas reales, todas a la misma dirección. Cambios aprobados por Danny en el hilo del proyecto.
- **Otra numeración de referencia (X):** solo se usa para detectar que una etiqueta ha salido de la cámara. Nunca separa paquetes por sí sola: si coincide la dirección, se pregunta. Motivo: dos GLS compartían una numeración, y una GLS releída la leyó distinta y se contó dos veces.
- **Origen impreso:** dos etiquetas del mismo operador y la misma dirección con distinto origen impreso («GLS» y «GLS (Logisfashion)») son paquetes distintos y se guardan sin preguntar (`parcelOrigin`). Riesgo conocido: si en una relectura de la etiqueta con origen no se ve el origen, se contaría un paquete de más.
- **Relación con el origen:** un remitente o almacén (Logisfashion) solo se aplica si se leyó en una lectura completa de la misma etiqueta, en los últimos 3 s y con el mismo código de paquete. Una red que entrega siempre a través del operador (Cainiao → Ecoscooting) se mantiene durante toda la etiqueta.
- **Código de barras: probado y retirado.** ZXing con la imagen de la cámara no leyó ningún código en 42 fotogramas (en el Mac, 2 de 9 etiquetas). ML Kit leyó códigos en 6 de 80 fotogramas. No evitó la pregunta y no ahorró tiempo, así que se retiró por la regla de Danny: nada que aumente los tiempos.
- **Batería:** `test/regression/same_address_failures_test.dart` cubre los fallos de ese día: GLS guardada dos veces, GLS normal frente a Logisfashion, Ecoscooting guardada como GLS, Cainiao, Correos Express y Amazon bloqueadas, GLS releída como paquete nuevo, y las 8 etiquetas en el orden de prueba.
