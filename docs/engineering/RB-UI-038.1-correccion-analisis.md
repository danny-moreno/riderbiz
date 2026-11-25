# RB-UI-038.1 — Corrección de los cinco avisos de análisis

Se corrigen los tres avisos curly_braces_in_flow_control_structures de
location_delivery.dart añadiendo bloques a las salidas anticipadas del GPS.
NativeRouteProposal utiliza un parámetro formal de inicialización para su
callback acceptCandidate; su método accept(signal) conserva el comportamiento.
workday_preparation.dart utiliza el elemento nulo ?operatorSelector en la lista.

No cambian las decisiones, la asignación de operadores, los resultados de la
ubicación ni los datos. Se conservan íntegros los demás archivos de v38.

El paquete reconoce los hashes de las fuentes v38 ya aplicadas, crea una copia
previa y mantiene el análisis sin ignorar avisos. La instalación completa requiere
que Flutter analyze y las pruebas terminen correctamente en el Mac.
No se ha ejecutado Flutter en esta sesión: el SDK no está disponible aquí.
