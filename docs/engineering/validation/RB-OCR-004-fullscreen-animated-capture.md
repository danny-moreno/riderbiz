# RB-OCR-004 - Camara completa y confirmacion animada

## Estado

PREPARADO el 2026-10-27. Analisis, pruebas y validacion fisica pendientes.

## Cambio de diseno autorizado

El 2026-10-27 el usuario pidio aplicar el segundo diseno: imagen de camara
a pantalla completa con controles y confirmacion superpuestos. Sustituye la
distribucion de camara y banda inferior separadas de RB-OCR-003.

La captura no usa AppBar ni reserva una banda fuera de la imagen. El visor
ocupa todo el cuerpo de la pantalla. Los controles respetan SafeArea. La
visibilidad de las barras del sistema sigue dependiendo de Android; no se
solicita un modo inmersivo que oculte la navegacion del sistema.

La imagen mantiene su relacion de aspecto y cubre el visor mediante recorte
centrado de los margenes sobrantes. No se deforma ni se garantiza ver todo el
fotograma original. La relacion se actualiza con la orientacion del controlador.

El recorte es visual: el OCR continua recibiendo el fotograma completo de la
camara. No se ha implementado un area de reconocimiento limitada a los pixeles
visibles. Las pruebas siguen siendo con una unica etiqueta sintetica por imagen.

## Confirmacion y continuidad

- Tarjeta verde LEIDO con referencia sintetica y operador.
- Entrada: desplazamiento ascendente y fundido de 180 ms.
- Permanencia: 1640 ms.
- Salida: desplazamiento ascendente y fundido de 180 ms.
- Duracion total programada: 2000 ms, incluida entrada y salida.
- Si llega otra referencia confirmada, su aviso sustituye al anterior de
  inmediato; no se encolan etiquetas ni se pausa la captura.
- Reconstruir el widget por otro fotograma no reinicia el mismo aviso.
- Error rojo FALLO DE LECTURA con entrada y salida; un error sin cambios no
  repite continuamente la animacion. El reintento de camara sigue accesible.
- FINALIZAR LECTURA sigue activo durante la animacion y conserva el resumen
  de lote y Nueva prueba del prototipo anterior.
- Con animaciones reducidas del sistema, el aviso es estatico y mantiene los
  dos segundos. No se simula una zona de carga que todavia no se calcula.

Una constante compartida alinea el temporizador de la sesion y la duracion
de la animacion. En hardware la presentacion depende de la programacion de
fotogramas; las pruebas de tiempo virtual no miden la latencia fisica real.

La captura sigue exigiendo dos lecturas completas coincidentes y mantiene la
deduplicacion del lote en memoria. No cambia la extraccion GLS/ALFA/BETA,
no guarda paquetes, no prepara rutas y no resuelve el fallo iOS Pods_Runner.

## Verificacion pendiente

Ocho pruebas de distribucion y animacion sustituyen las cuatro de la banda
inferior anterior. Verifican cobertura sin deformacion en movil y tablet,
estabilidad del visor, fases de entrada y salida, no repeticion por reconstruir,
reemplazo inmediato, acceso a finalizar, errores y animaciones reducidas.

La prueba de caducidad de la sesion pasa de 800 ms a 2000 ms y comprueba que
la confirmacion siga disponible a los 1800 ms. No se declaran estas pruebas
aprobadas antes de ejecutarlas con Flutter.

Validacion fisica prevista en Samsung SM-X210: imagen completa en el cuerpo
de la pantalla en vertical y horizontal; dos etiquetas ficticias consecutivas;
aviso que entra y desaparece; sin duplicados; finalizar durante el aviso;
resumen y nueva prueba. No acredita etiquetas reales ni compatibilidad iOS.
