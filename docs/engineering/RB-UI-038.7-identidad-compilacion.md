# RB-UI-038.7 — Identidad de compilación coherente

Resultado comunicado de v38.6: suite Flutter completa con 1144 aprobadas,
0 fallidas y 0 omitidas. La instalación se detuvo al comprobar la fuente
dashboard_overview.dart. No se declara instalado el APK de esta revisión.

Causa: riderbiz-build.json conservaba el SHA-256 de dashboard_overview.dart
anterior al ajuste de interlineado de v38.4, aunque payload.json ya contenía
el hash correcto. El verificador de despliegue rechazó correctamente el desfase.

Se actualiza únicamente ese hash de sources al contenido aprobado del paquete,
y uiPackage a RB-UI-038.7. Los restantes 88 hashes se conservan, incluidos los
de los dos archivos propios del repositorio que no se distribuyen aquí.
No se recalculan ni aceptan automáticamente hashes de fuentes locales del Mac.
Todos los archivos Dart y todas las pruebas son idénticos a v38.6.

El instalador coteja ahora las dos identidades de todas las fuentes distribuidas
antes de aplicar cambios. Una incoherencia se rechaza en la comprobación previa,
antes de pruebas o compilación. El despliegue mantiene todas sus comprobaciones
de fuentes, entrada, recursos, dependencia del escáner y APK instalado.

Verificación local: hashes de las fuentes distribuidas y regresión deliberada
con la identidad anterior; sintaxis Python; actualización desde base sintética
v38.6; idempotencia, copia/restauración exacta y rechazo de cambios desconocidos.
Se ejecuta la batería Python existente del despliegue. No hay Flutter, Android
SDK ni Samsung en este entorno; compilación e instalación reales requieren
la ejecución en el Mac. El instalador conserva análisis y pruebas obligatorios.
