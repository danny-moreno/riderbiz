# RB-UI-038.5 — Condiciones de las ocho pruebas fallidas

Fuente: riderbiz_pruebas_completas_20261115_231517_419565.txt.
Flutter 3.47.2 y Dart 3.13.2. Análisis sin incidencias. Las ocho regresiones de
navegación superadas. Bloque siguiente: 317 aprobadas, 8 fallidas, 0 omitidas.
La suite completa y la instalación Android no llegaron a ejecutarse.

## Causas y cambios

1. Una prueba de error de escritura creaba WorkspaceStore con writeData pero
   sin readData. El constructor inicializaba SharedPreferencesAsync e intentaba
   acceder a una plataforma no registrada en esa prueba. Se inyecta lectura
   nula, conservando la escritura que falla y todas las expectativas de rollback
   y reintento. No se modifica WorkspaceStore ni se omiten errores reales.
2. Cuatro variantes de alineación usaban setSurfaceSize(390, 1000), mientras
   MediaQuery conservaba el ancho de vista por defecto (800). La anchura de
   logotipo pedida era 800/3 y quedaba limitada a 262 por AppBar, en vez de 130.
   Una prueba GPS tenía el mismo desacuerdo para 390 × 780: la cabecera era
   max(56, (800/3)/(1024/196)+16) = 67,041666... en vez de 56.
   Esas cinco variantes pasan a configurar tester.view.physicalSize y
   devicePixelRatio=1, con restablecimiento en teardown. Se añade comprobación
   explícita de MediaQuery.size. Se conservan los valores esperados originales
   de logotipo, cabecera, acciones, mapa y navegación.
3. Las dos pruebas de PDF pulsaban expense-scan antes de completar el layout
   posterior al scroll. El registro confirma tap en (210.5, 610), fuera de
   la vista 800 × 600. La adquisición no ocurría: después fallaban receipt!
   y la búsqueda de Factura.pdf. Un helper completa scroll y frames, comprueba
   el objetivo táctil y pulsa; también se usa al cancelar la importación.
   Se añaden contadores de adquisiciones. Se conservan las comprobaciones de
   guardado, exclusión de repeticiones, PDF persistido y borrado del borrador.

## Alcance y verificación

Solo cambian cuatro archivos de prueba y esta nota respecto a v38.4.
Todos los archivos de producción son idénticos. Las ocho pruebas de navegación
permanecen idénticas. No se eleva ninguna tolerancia ni se desactiva una prueba.

Verificación local: integridad, compilación de scripts Python, actualización
sobre base sintética v38.4, idempotencia, restauración exacta y rechazo de
contenido no reconocido. También se cotejan los ocho fallos del registro y
las expectativas originales que deben conservarse. Este entorno no dispone
de Flutter ni del Samsung. Los resultados de v38.5 requieren ejecución en el
Mac; el instalador sigue exigiendo análisis y pruebas antes de instalar.
