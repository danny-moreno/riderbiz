# RB-OCR-034 · Prueba de encuadre guiado del destinatario

Estado: IMPLEMENTACIÓN DE PRUEBA. Pendiente de análisis y pruebas Flutter en el Mac y de validación física en el Samsung RF8M204LPGA. No declara mejora de velocidad o precisión demostrada.

## Alcance aprobado

Rectángulo horizontal visible sobre la cámara. Debajo: «Encuadra nombre, dirección y código postal» y «Acerca el móvil si la letra es pequeña». Se conserva la distribución de Preparación de jornada, las pantallas de Gastos/Furgoneta v33.3, los controles existentes de captura y las reglas de registro de paquetes.

La vista y el recorte usan la misma transformación centrada de CoverCameraPreview. La rotación y la proporción de la captura deben corresponder con la vista. Una captura incompatible no activa una lectura de toda la etiqueta como sustituto. Un cambio de vista invalida los resultados pendientes.

## Dos entradas de la misma captura

1. El OCR de destinatario recibe únicamente el recorte real del rectángulo, con la resolución original y preparación de contraste alternada. No requiere enseñar un modelo de operador.
2. El OCR contextual recibe una imagen en escala de grises de hasta 960 píxeles por lado mayor, con el área del destinatario en blanco. Solo se conservan los nombres de marcas reconocidas por la lista existente; los otros textos no se incorporan a los campos de dirección.
3. El detector visual de operadores existente continúa usando la misma captura. No se traslada una detección del paquete anterior. Se mantienen la distinción marca/transportista y los bloqueos por conflicto o información insuficiente.

Las regiones se procesan por separado; el destinatario no identifica al operador y el contexto del operador no suministra la dirección. Se mantiene la confirmación entre capturas independientes. No se exige mantener la mano inmóvil un tiempo fijo. Las imágenes temporales se limpian tras su uso y el diagnóstico registra dimensiones y tiempos, sin textos personales.

Las líneas claramente identificadas como piso/puerta o número de calle separado se conservan en la dirección. Dos direcciones distintas dentro del marco siguen siendo ambiguas.

## Condiciones de prueba física

Comparar con la v33.3 usando el mismo dispositivo y lote: luz habitual, poca luz, movimiento normal de la mano, sombras, reflejos, letra pequeña, arrugas e inclinación. Mantener las opciones Auto/Encendida/Apagada, enfoque automático, exposición y flujo de frames existentes. Esta entrega no acredita por sí sola que todas esas condiciones estén superadas.

Por etiqueta registrar: si destinatario/dirección/CP/operador coinciden con la impresión, si el piso y la puerta se conservan, número de reencuadres, tiempo hasta la confirmación y zona asignada. Probar también remitente visible fuera del marco, operador fuera de vista, marcas contradictorias y dos bultos con el mismo destino. El mecanismo existente «Registrar otro paquete con estos datos» se conserva para ese último caso; no se afirma una deduplicación por código de envío que aún no está integrada.

## Instalación y regreso

El lanzador crea una copia previa de fuentes, exige análisis y suite completa sin omisiones, compila la APK de perfil y comprueba la identidad instalada. Se activa con OCR_GUIDED_RECIPIENT=true. El lector anterior sigue disponible en el código al compilar sin ese indicador; para volver físicamente a v33.3 se deben restaurar las fuentes de la copia y recompilar/verificar, nunca borrar datos o desinstalar.

No se incorpora el rediseño de Preparación de jornada que fue rechazado. El modelo general multioperador RB-OCR-PEND-001 continúa pendiente de validación independiente.
