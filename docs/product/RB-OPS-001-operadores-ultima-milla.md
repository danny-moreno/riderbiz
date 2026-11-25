# RB-OPS-001 · RiderBiz trabaja solo con operadores de última milla

- Estado: aprobado por Danny (22/11/2026).
- Relacionado: listado único `apps/mobile/tool/operators/operadoras_espana.json` (v0.5), RB-OCR-039 (el operador es necesario para guardar), DEC-2026-001.

## Problema
Las etiquetas reales llevan marcas que no entregan el paquete: almacenes y remitentes (Logisfashion), plataformas de envío (pegatina «PILOT – CORREOS STD») o redes de origen (Cainiao). Si el lector las tomaba como operador, el paquete se asignaba mal o no se guardaba por «varios operadores».

## Evidencia
- Etiqueta Logisfashion: lleva impreso «OTV_GLS». Logisfashion es un operador logístico de moda (almacenes en Guadalajara); la entrega la hace GLS.
- Etiqueta Cainiao + Ecoscooting: Cainiao (Alibaba) compró Ecoscooting en 2022 y la usa como red de reparto en España (Alimarket).
- DPD opera en España a través de SEUR.
- DHL tiene en España dos redes con tarifas distintas: DHL Express y DHL eCommerce, antes DHL Parcel Iberia (Alimarket). En mayo de 2026 DHL anunció una alianza por la que CTT Express entrega envíos B2C de DHL: pendiente de verificar con etiquetas reales.

## Regla
1. El operador de un paquete es siempre el de última milla: quien lo entrega y cobra. Con él se hace la contabilidad.
2. Un remitente, almacén o plataforma nunca es operador y nunca bloquea la lectura.
3. Una red que en España entrega a través de otro operador se lee como ese operador (`lastMile` en el listado): Cainiao → Ecoscooting, DPD → SEUR. No se ofrecen para dar de alta.
4. DHL se gestiona como dos operadores de última milla (DHL Express y DHL Parcel / DHL eCommerce). La etiqueta «DHL» se acepta para el que el repartidor tenga dado de alta.
5. El reconocimiento sigue usando solo el nombre exacto impreso, nunca el parecido.

## Operador elegido cuando la etiqueta no muestra ninguno
Decisión de Danny en el hilo del proyecto (22/11/2026, mensaje cmsg_01NWyCGge5rcZj482Kj2hqET55U8bqtfxzLoQrpP3QjHUH). Evidencia: en la prueba de ese día, la cámara vio la marca de Correos Express en 2 de 63 fotogramas («ePAQ24» y los logos son pequeños); la dirección estaba confirmada a los 3,3 s, pero la lectura esperaba sin límite al operador.
- Si la dirección está completa y la etiqueta no muestra ningún operador, se usa el operador elegido para la lectura (`OperatorEvidenceSource.selected`).
- Ajuste del 22/11/2026, tras la prueba de ese día (mensaje cmsg_01NWyCGge5rcZj482Kj2hqET4k8KHugxv4od9DyNF5ki8S): un paquete de otro operador se registró con el operador elegido. Desde entonces el operador elegido nunca se aplica en silencio. La app pregunta «No veo el operador · ¿Este paquete es de X?» y el repartidor lo confirma con un toque. Danny aprobó este ajuste en el hilo del proyecto (mensaje cmsg_01NWyCGge5rcZj482Kj2hqETJopDaJ11atXRzEm5Msepqs). Diagnóstico: `REAL_OPERATOR_SELECTED confirmed=true` y `REAL_OCR_SAVED_OPERATOR` (operador y origen de cada guardado).
- Se muestra como «Operador · elegido» en «Leído», en el informe de jornada y en su CSV, para distinguirlo de un operador leído por la cámara. Diagnóstico: `REAL_OPERATOR_SELECTED`.
- Nunca se aplica a Amazon (siempre necesita sus 4 cifras) ni a redes que no son de última milla. Nunca se impone a un operador visible: si la cámara ve otro, sigue el aviso de operador distinto.
- Tests: `operators_catalog_sync_test.dart` (fromSelected) y `guided_recipient_test.dart` (sesión sin marca visible).

## Amazon: el código 2D solo identifica la etiqueta
Aclaración de Danny en el hilo del proyecto (22/11/2026, mensaje cmsg_01NWyCGge5rcZj482Kj2hqETDZQ7tM1ZxhCaZnH3LJN1YF): el código 2D es una referencia de la distribución de la etiqueta y sirve solo para identificar que es de Amazon, porque el logo queda fuera del recuadro. Evidencia: en la prueba de ese día, una Amazon tardó 19,9 s esperando a descodificar el 2D dos veces.
- Una vez identificada Amazon (por su código, su nombre o como operador elegido sin otro operador visible), la dirección confirmada basta para guardar.
- Las 4 cifras, cuando se leen, siguen distinguiendo paquetes del mismo destino (RB-OCR-039). Si no se leen, dos paquetes con la misma dirección se resuelven con «otro paquete», como en los demás operadores.
- Tests: `guided_recipient_test.dart` (Amazon sin cifras descodificadas; Amazon elegido sin operador visible).

## Cómo se muestra la relación
Una sola línea, sin pasos extra: «Operador (Origen)», por ejemplo «GLS (Logisfashion)» o «Ecoscooting (Cainiao)». Es el formato pedido por Danny el 22/11/2026 (mensaje cmsg_01NWyCGge5rcZj482Kj2hqET9wC8dYJcJDk36kjEuoh51s) para todas las pantallas, los informes y el CSV, y para todas las relaciones del listado. Sustituye a «Operador · vía Origen»; los datos guardados con el formato anterior se muestran igual.
- Lectura: en la confirmación «Leído» y en el aviso de completar lectura.
- Informe de jornada y su CSV: recuento por «Operador (Origen)». Es informativo; las líneas de contabilidad usan solo el operador de última milla.
- Resumen de trabajo (periodo): el mismo recuento del mes.
Orígenes reconocidos por su nombre exacto impreso: Logisfashion, Sendcloud y Packlink (remitentes y plataformas del listado), y las redes con `lastMile` (Cainiao, DPD).

## Criterios de aceptación (tests)
- `operators_catalog_sync_test.dart`: Cainiao sola o con Ecoscooting → Ecoscooting; DPD → SEUR; Logisfashion + OTV_GLS → GLS; dos redes distintas siguen en conflicto; DHL Parcel/Express/eCommerce aceptan la etiqueta DHL; Correos Express no acepta Correos.
- `operators_catalog_sync_test.dart`: «GLS (Logisfashion)», «Ecoscooting (Cainiao)», «SEUR (DPD)»; Logisfashion sola nunca es operador; recuento del informe.
- `real_label_layouts_test.dart`: Cainiao + Ecoscooting sin conflicto; «PILOT – CORREOS STD» no es operador; «PAMPLONA 310» no es la localidad.

## Límite conocido
Si un repartidor trabaja a la vez para DHL Express y DHL Parcel, la etiqueta no distingue la red: se usa el operador seleccionado en la lectura.

## Operador dado de alta leído en la etiqueta (24/11/2026)
Regla de Danny en el hilo del proyecto (24/11/2026). Evidencia: en la prueba de ese día, la ventana de «operador distinto» paró la lectura de 1,3 a 12,8 s en Amazon, GLS y Ecoscooting.
- Si la etiqueta muestra con claridad (lectura repetida) un operador que el repartidor tiene dado de alta, RiderBiz lo toma sin preguntar y el paquete conserva ese operador. Diagnóstico: `REAL_OPERATOR_AUTO`.
- Solo si el operador no está dado de alta, RiderBiz avisa y, con la confirmación del repartidor, empieza el flujo de nuevos operadores.
- Si la etiqueta encaja con dos operadores dados de alta (DHL Express y DHL Parcel), sigue saliendo la ventana.
- Test: `registered_operator_auto_test.dart`.

## Cambio de contenedor (24/11/2026, aprobado por Danny; programado, pendiente de instalar)
Dato de campo de Danny: se lee por contenedor de un solo operador, y entre paquete y paquete pasan de 50 a 70 s. Si pasan 90 s sin guardar ninguna lectura y no se ha cambiado el operador, aparece bajo el recuadro «¿Sigues con X?», con un toque para seguir o para elegir otro operador dado de alta. Si se lee un operador dado de alta con claridad, la pregunta se cierra sola. Una etiqueta sin operador visible espera la respuesta. Tests: `container_change_panel_test.dart`.
