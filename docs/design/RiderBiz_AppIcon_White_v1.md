# RiderBiz · Icono de aplicación con fondo blanco · v1

Fecha: 27 de octubre de 2026. Cambio solicitado por Danny en esta conversación.

Se elige fondo blanco puro #FFFFFF para dar mayor visibilidad al icono.
El isotipo y sus colores Midnight, Volt y Aqua proceden de los activos oficiales.
La variante anterior llamada White utiliza Cloud #F6F8F7; se introduce este
fondo blanco solo en el icono de la aplicación.

## Procedencia y elaboración

- Maestro vectorial oficial: RiderBiz_AppIcon_Master.svg, en 08_SOURCE_SVG_AND_TOKENS.
  https://drive.google.com/file/d/19d1OaDIsmLaDdNhtC-mysBSfmWcNvSJt/view
- Capa adaptativa oficial: Android_Adaptive_Icon_Foreground_432x432.png, en 03_APP_WEB_ICONS.
  https://drive.google.com/file/d/1LYnNJDZuPfCpqznRJRZPhgP7uJFUkMLa/view
- Referencia de composición anterior: RiderBiz_AppIcon_1024x1024.png.
  https://drive.google.com/file/d/1wCAsmJc1qEv5MXM4V95L7d_KVa0ifp8Q/view

Los PNG de fondo blanco se exportan desde los trazados del maestro, con su
recorte original, una escala uniforme y posición equivalente al icono aprobado.
No se reconstruye el logotipo ni se alteran sus trazados, proporciones o colores.
El PNG adaptativo de primer plano se utiliza sin modificar sus bytes; la capa
de fondo se define en Android mediante el color #FFFFFF.

## Integración Android

El instalador cambia exclusivamente android:icon y android:roundIcon del
elemento application de apps/mobile/android/app/src/main/AndroidManifest.xml.
Ambos apuntan a @mipmap/riderbiz_launcher_white. Conserva el resto del manifiesto.
Añade recursos nativos nuevos y conserva los archivos de iconos anteriores.

- Densidades: mdpi 48 px, hdpi 72 px, xhdpi 96 px, xxhdpi 144 px y xxxhdpi 192 px.
- Android 26 o posterior: definición adaptativa con primer plano y fondo separados.
- Fuente de 1024 px: apps/mobile/branding/RiderBiz_AppIcon_White_1024x1024.png.
- No introduce paquetes de Flutter ni cambia código Dart o el flujo OCR.
- La integración iOS, web y macOS no se modifica mediante este instalador.

## Verificación y reversión

Se verifican dimensiones PNG, fondo blanco opaco y ausencia de cambios en los
trazados vectoriales y bytes del primer plano adaptativo. El instalador valida
antes de escribir, crea una copia previa y permite --restore RUTA_COPIA.
La restauración rechaza sobrescribir ediciones posteriores.

La comprobación final requiere reconstruir e instalar la app y comprobar el
icono en el lanzador del Samsung. Esta entrega no afirma que el icono ya esté
instalado en el teléfono ni que se haya superado una compilación Android local.
No es necesario borrar los datos de la aplicación para aplicar este cambio.

Referencias técnicas:
- https://docs.flutter.dev/deployment/android#add-a-launcher-icon
- https://developer.android.com/develop/ui/compose/system/icon_design_adaptive
