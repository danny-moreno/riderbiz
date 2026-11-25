# RB-UI-038.2 — La barra inferior conserva el espacio del contenido

La quinta celda introducía Center sin heightFactor dentro de la Row de
navegación. Con una altura máxima acotada por Scaffold, Center puede ocupar toda
esa altura. La fila toma entonces la altura de la pantalla y deja al cuerpo sin
espacio. Esto concuerda con los fallos de visibilidad en navegación y simulación
reportados, incluido el saludo ausente aunque la pantalla exista.

La corrección de producción es solo Center(heightFactor: 1): su altura se ajusta
al botón de 48 dp, y la fila conserva la altura necesaria para los demás accesos.
No se cambia el contenido, el saludo, el flujo ni las expectativas de las pruebas
existentes. Se añade una regresión de geometría/visibilidad para dos tamaños,
ambos temas y texto normal/ampliado. Se mantienen los objetivos táctiles.

El instalador ejecuta primero esa regresión, después las pruebas de inicio,
Dashboard y jornada, y finalmente la suite completa de Flutter. No se desactiva
ni se elimina ninguna prueba. Las fuentes v38.1 se reconocen por sus hashes y
se actualizan con copia previa.

Esta sesión no tiene el SDK ni el dispositivo. Solo se han comprobado aquí la
sintaxis Dart y la integridad y operaciones del instalador. La corrección de los
41 fallos reportados debe confirmarse ejecutando todas las pruebas en el Mac;
no se presenta como un resultado de Flutter ya obtenido.
