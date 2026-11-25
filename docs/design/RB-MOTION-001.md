# RB-MOTION-001 · Movimiento de interfaz RiderBiz

Fecha: 27 de octubre de 2026. Propuesta implementada para el lector sintético.

## Clasificación por adecuación a RiderBiz

Es una decisión de diseño para una app de trabajo repetitivo; no es una
clasificación estadística de popularidad o rendimiento de las apps del mercado.

| Orden | Familia | Ventaja | Aplicación recomendada |
|---|---|---|---|
| 1 | Material Motion funcional: fundido, desplazamiento corto y escala | Reconocimiento inmediato de estados; sistema consistente | Base del lector y sus ventanas |
| 2 | Muelles e interacción directa de iOS | Movimiento natural que acompaña al gesto | Paneles y navegación gestual; rebote mínimo |
| 3 | Transformación de contenedor / elemento compartido | Mantiene la relación entre origen y detalle | Paquete → ficha, operador → informe |
| 4 | Fluent: revelado y coreografía breve | Cambios ordenados y jerarquía clara | Contabilidad, listados e informes |
| 5 | Microanimaciones vectoriales, Rive o Lottie | Ilustraciones e iconos expresivos | Alta, ayuda y presentación de funciones |

La elección es una adaptación funcional inspirada en Material, implementada
con las primitivas existentes de Flutter. No añade Rive, Lottie, paquetes,
recursos remotos ni la implementación de física M3 Expressive. Se evita que
la cámara o la siguiente lectura dependan del final de una animación.

## Identidad verificada

Fuente: RiderBiz_Corporate_Identity_v1.3.2_PRODUCTION_FINAL, README aprobado y
riderbiz-brand-tokens.json de Google Drive, consultados para esta revisión.
Midnight #102D33, Volt #B9F227, Aqua #22C8B7, Cloud #F6F8F7 y Graphite #172125.
Volt y Aqua se usan sobre Midnight, no como texto corriente sobre blanco.
El rojo semántico se reserva para fallos de cámara. El éxito también se
comunica con LEÍDO y un check; no depende únicamente del color.

El claim permanece «muévete. entrega. crece.». No se reconstruye ni cambia el
logotipo. La tipografía hereda el Theme de la app; este ajuste no instala
fuentes ni sustituye el wordmark. La guía prescribe Poppins como familia de
apoyo para la integración de marca completa.

## Movimiento aplicado

- Confirmación: entrada de 180 ms con opacidad, desplazamiento vertical corto
  y escala 0,965 → 1. Check dibujado entre los 40 y 180 ms. Aviso visible
  durante los mismos 2000 ms totales, con salida de 180 ms. Nueva referencia
  sustituye de inmediato la anterior, incluso durante la entrada.
- Zona: mantiene los 5 segundos. Entrada con escala 0,88 → 1,012 → 1, breve
  desplazamiento lateral y salida suave. No infiere ni altera la zona.
- Contador: fundido y desplazamiento de 160 ms únicamente al cambiar el
  número aceptado. El contador no se incrementa por la animación.
- Búsqueda: tarjeta estática Midnight con acento Aqua y mensaje «Mantén la
  etiqueta visible hasta LEÍDO». Sin pulsos, shimmer ni progreso inventado.
- Accesibilidad: reducir movimiento elimina desplazamientos y escalas y
  muestra el check completo; conserva mensajes y duración. Texto grande,
  móvil estrecho y horizontal deben mantener disponible Finalizar lectura.

La confirmación usa Midnight con acento Volt; sustituye el verde anterior por
una composición coherente con la marca. Zona y contador conservan su posición.
RepaintBoundary limita el alcance del repintado de los elementos animados.
No se añaden desenfoques de fondo ni bucles permanentes sobre la cámara.

## Alcance y validación

Se actualizan las ventanas de lectura y zona, el contador y sus tokens.
No se modifica el reconocedor, resolución, enfoque, cadencia, parser,
consenso, duplicados ni almacenamiento. Las transiciones del resto de la app
se describen como recomendaciones; no se afirma que estén integradas.

Se entregan pruebas de dibujo del check, modo sin movimiento, sustitución
rápida, búsqueda sin bucles, texto grande y acceso al botón. Las suites de
layout y zona anteriores deben conservar sus contratos de 2 y 5 segundos.
La comprobación física de fluidez, temperatura y lectura sigue pendiente
en el Samsung SM-G973F; una animación más fluida no acredita acelerar OCR.

Validación local: 19 pruebas de widgets superadas con Flutter 3.47.8 / Dart
3.13.7 en un paquete aislado que contiene los componentes de interfaz reales,
las suites previas de layout y zona y las seis pruebas nuevas de movimiento.
Se comprueban 320 × 568, 844 × 390 y texto al 180 %. La vista previa HTML
también se comprueba con Chromium: lectura, dos confirmaciones consecutivas,
finalización, reinicio, reducción de movimiento y ancho de 320 píxeles.
No equivale a ejecutar la suite completa del repositorio ni a medir FPS
o rendimiento OCR en Android. El instalador verifica las versiones de origen,
el alcance de cinco archivos, copias previas y restauración protegida.

## Fuentes primarias

- Material: https://m3.material.io/styles/motion/overview/how-it-works
- Material, patrones: https://m2.material.io/design/motion/the-motion-system.html
- Apple: https://developer.apple.com/design/human-interface-guidelines/motion
- Fluent: https://fluent2.microsoft.design/motion
- Rive: https://rive.app/docs/editor/state-machine/state-machine
- Lottie: https://lottie.airbnb.tech/
- Marca: https://drive.google.com/file/d/1VeiMEt9fWzOx3860lcEbJBDfbBxxFaCS/view
