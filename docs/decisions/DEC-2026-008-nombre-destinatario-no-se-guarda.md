# DEC-2026-008 · RiderBiz no guarda el nombre del destinatario

- **Fecha:** 23/11/2026.
- **Decisión de:** Danny, en el hilo del proyecto (mensajes cmsg_01NWyCGge5rcZj482Kj2hqETK1AQJkJCuRW3m6BuHLemQR y cmsg_01NWyCGge5rcZj482Kj2hqET6wQTdurePBt6UWUhyDVDP8).
- **Relacionado:** DEC-2026-002 (conservación y eliminación de datos personales, RGPD), DEC-2026-006 (cumplimiento UE como condición de bloqueo), ADR-003 (retención), RB-OCR-039 (prioridad de lectura).

## Decisión
1. El optimizador de rutas solo necesita la dirección. El nombre del destinatario no es necesario para RiderBiz.
2. **En la V1, RiderBiz no guarda ni almacena el nombre del destinatario en ningún caso:** ni en la base local, ni en las jornadas, ni en el historial, ni en los cierres, informes, CSV o registros de diagnóstico.
3. Solo cuando RiderBiz tenga acuerdos con los operadores para trabajar mediante API, y entonces solamente, se podrá guardar esa información. Será conforme a la normativa de protección de datos (RGPD y LOPDGDD): con su base jurídica, el contrato de encargo de tratamiento que corresponda y la actualización del registro de actividades de tratamiento (RoPA) y de la evaluación de impacto si procede.

## Aplicación en la app (V1)
- La captura guarda el nombre vacío. Al abrir la app se borran los nombres que hubieran guardado versiones anteriores, en la base de capturas y en los datos de jornada, historial y cierres.
- Ninguna pantalla muestra ni pide el nombre.
- La lectura de la cámara procesa la imagen de la etiqueta solo en memoria y en el momento. El modelo de Amazon usa la posición de las líneas para localizar la dirección. Nada de eso se guarda.
- La identificación del paquete no depende del nombre: dirección y portal, número GLS, 4 cifras de Amazon o «Otro paquete» con un toque.
- Tests: `recipient_name_erasure_test.dart`, `capture_assignment_test.dart`, `ocr_route_bridge_test.dart`, `guided_recipient_test.dart`.

## Cambio en RB-OCR-039
El nombre del destinatario deja de ser el cuarto dato, opcional, de la lectura. Ya no se lee para guardarlo.

## Minimización y RoPA
Se elimina la categoría «nombre del destinatario» de los datos tratados por RiderBiz V1. Los datos de destino tratados son la dirección (calle, portal, piso o puerta), el código postal y la localidad, conservados según ADR-003. La política de privacidad y el RoPA completos siguen pendientes de redactar a petición de Danny. Esta decisión debe reflejarse en ellos.
