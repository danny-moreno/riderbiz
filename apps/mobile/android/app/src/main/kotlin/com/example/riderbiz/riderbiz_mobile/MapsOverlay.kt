package com.example.riderbiz.riderbiz_mobile

import android.app.KeyguardManager
import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Point
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import kotlin.math.roundToInt

/**
 * RB-NAV-002 (diseño aprobado por Danny, 05-12-2026): avisos de RiderBiz
 * encima de Google Maps durante el reparto. Franja de salida (8 s, sin
 * botones), burbuja en marcha y tarjeta de llegada con «Abrir parada».
 *
 * Solo pinta lo que le manda Dart: ID de la parada, número de paquetes,
 * portales y etiquetas. Nunca calles, destinatarios ni el texto de las
 * observaciones. No se muestra con la pantalla bloqueada: entonces Dart usa
 * la notificación de siempre.
 */
class MapsOverlay(
    private val context: Context,
    messenger: BinaryMessenger,
    private val bringToFront: () -> Unit,
) {
    private val channel = MethodChannel(messenger, "riderbiz/overlay")
    private val windows: WindowManager
        get() = checkNotNull(context.getSystemService(WindowManager::class.java))
    private val main = Handler(Looper.getMainLooper())
    private var shown: View? = null
    private var afterStrip: Runnable? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "canDraw" -> result.success(canDraw())
                "openSettings" -> {
                    try {
                        context.startActivity(
                            android.content.Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                android.net.Uri.parse("package:${context.packageName}")
                            ).addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                        )
                        result.success(null)
                    } catch (_: RuntimeException) {
                        result.error("overlay_settings", "No se pudieron abrir los ajustes.", null)
                    }
                }
                "show" -> {
                    @Suppress("UNCHECKED_CAST")
                    val data = call.arguments as? Map<String, Any?>
                    result.success(if (data == null) "unavailable" else show(data))
                }
                "hide" -> {
                    hide()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun canDraw(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && Settings.canDrawOverlays(context)

    private fun locked(): Boolean {
        val keyguard = context.getSystemService(KeyguardManager::class.java)
        val power = context.getSystemService(PowerManager::class.java)
        return keyguard?.isKeyguardLocked == true || power?.isInteractive == false
    }

    private fun show(data: Map<String, Any?>): String {
        if (!canDraw()) return "permission_required"
        if (locked()) return "locked"
        return try {
            val palette = Palette(data["dark"] == true, data["grouped"] == true)
            when (data["kind"]) {
                "strip" -> {
                    place(strip(data, palette), stripPlacement())
                    val next = Runnable {
                        afterStrip = null
                        if (!locked()) place(bubble(data, palette), bubblePlacement())
                    }
                    afterStrip = next
                    main.postDelayed(next, STRIP_MILLIS)
                }
                "bubble" -> place(bubble(data, palette), bubblePlacement())
                "arrival" -> place(arrival(data, palette), arrivalPlacement())
                else -> return "unavailable"
            }
            "shown"
        } catch (_: RuntimeException) {
            hide()
            "unavailable"
        }
    }

    /** Una sola vista a la vez: la nueva sustituye a la anterior. */
    private fun place(view: View, placement: WindowManager.LayoutParams) {
        hide()
        windows.addView(view, placement)
        shown = view
    }

    fun hide() {
        afterStrip?.let { main.removeCallbacks(it) }
        afterStrip = null
        val current = shown ?: return
        shown = null
        try {
            windows.removeViewImmediate(current)
        } catch (_: IllegalArgumentException) {
            // Android ya la quitó.
        }
    }

    private fun opened() {
        hide()
        try {
            bringToFront()
        } catch (_: RuntimeException) {
            // RiderBiz sigue disponible desde el icono.
        }
        channel.invokeMethod("opened", null)
    }

    // ---- Colores v1.1 (riderbiz_palette.dart) ----

    private class Palette(val dark: Boolean, val grouped: Boolean) {
        val surface = if (dark) Color.rgb(0x09, 0x17, 0x39) else Color.WHITE
        val foreground = if (dark) Color.rgb(0xF7, 0xF8, 0xFC) else Color.rgb(0x08, 0x0F, 0x27)
        val muted = if (dark) Color.rgb(0xC1, 0xCB, 0xE0) else Color.rgb(0x4A, 0x56, 0x6D)
        val soft = if (dark) Color.rgb(0x30, 0x3D, 0x56) else Color.rgb(0xEC, 0xF0, 0xF6)
        val walk = if (dark) Color.rgb(0xFF, 0x8A, 0xD8) else Color.rgb(0xA3, 0x19, 0x6F)
        val night = Color.rgb(0x03, 0x0D, 0x2C)
        val volt = Color.rgb(0xB9, 0xF2, 0x27)
        val midnight = Color.rgb(0x10, 0x2D, 0x33)
        /** Borde: magenta en un grupo a pie; si no, volt (oscuro) o noche (claro). */
        val accent = if (grouped) walk else if (dark) volt else night
        /** Texto sobre magenta o volt. */
        val onAccent = if (grouped) (if (dark) night else Color.WHITE) else (if (dark) midnight else Color.WHITE)
    }

    // ---- Medidas ----

    private fun dp(value: Int): Int = (value * context.resources.displayMetrics.density + .5f).toInt()

    @Suppress("DEPRECATION")
    private fun area(): Point {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val metrics = windows.maximumWindowMetrics
            val insets = metrics.windowInsets.getInsetsIgnoringVisibility(
                WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout()
            )
            return Point(
                metrics.bounds.width() - insets.left - insets.right,
                metrics.bounds.height() - insets.top - insets.bottom
            )
        }
        return Point().also { windows.defaultDisplay.getSize(it) }
    }

    private fun placement(width: Int, touchable: Boolean, gravity: Int, x: Int, y: Int) =
        WindowManager.LayoutParams(
            width, WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                (if (touchable) 0 else WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE),
            PixelFormat.TRANSLUCENT
        ).apply {
            this.gravity = gravity
            this.x = x
            this.y = y
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                setFitInsetsTypes(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                setFitInsetsIgnoringVisibility(true)
            }
        }

    /** Debajo del rótulo de giro de Maps. */
    private fun stripPlacement() =
        placement(area().x - dp(24), false, Gravity.TOP or Gravity.CENTER_HORIZONTAL, 0, dp(120))

    /** A la derecha, a media altura; se puede arrastrar. */
    private fun bubblePlacement(): WindowManager.LayoutParams {
        val size = dp(BUBBLE + 8)
        val area = area()
        return placement(size, true, Gravity.TOP or Gravity.LEFT,
            (area.x - size - dp(10)).coerceAtLeast(0), (area.y * 0.42f).roundToInt())
            .apply { height = size }
    }

    /** Encima de la barra inferior de Maps. */
    private fun arrivalPlacement() =
        placement(area().x - dp(24), true, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL, 0, dp(104))

    // ---- Vistas ----

    private val semiBold: Typeface by lazy { font("Poppins-SemiBold.ttf", Typeface.DEFAULT_BOLD) }
    private val bold: Typeface by lazy { font("Poppins-Bold.ttf", Typeface.DEFAULT_BOLD) }
    private val regular: Typeface by lazy { font("Poppins-Regular.ttf", Typeface.DEFAULT) }

    private fun font(name: String, fallback: Typeface): Typeface = try {
        Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/$name")
    } catch (_: RuntimeException) {
        fallback
    }

    /** Tamaños en sp: respetan «Texto grande» del sistema. */
    private fun text(value: String, sp: Float, color: Int, face: Typeface, lines: Int = 2) =
        TextView(context).apply {
            text = value
            setTextColor(color)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, sp)
            typeface = face
            maxLines = lines
            ellipsize = TextUtils.TruncateAt.END
            includeFontPadding = false
        }

    private fun rounded(color: Int, radius: Int, stroke: Int = 0, strokeColor: Int = 0) =
        GradientDrawable().apply {
            setColor(color)
            cornerRadius = dp(radius).toFloat()
            if (stroke > 0) setStroke(dp(stroke), strokeColor)
        }

    private fun icon(resource: Int, color: Int, size: Int) = ImageView(context).apply {
        setImageResource(resource)
        setColorFilter(color)
        layoutParams = LinearLayout.LayoutParams(dp(size), dp(size))
        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
    }

    private fun strip(data: Map<String, Any?>, p: Palette): View {
        val row = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            background = rounded(p.surface, 16)
            clipToOutline = true
            elevation = dp(6).toFloat()
        }
        row.addView(View(context).apply { setBackgroundColor(p.accent) },
            LinearLayout.LayoutParams(dp(6), LinearLayout.LayoutParams.MATCH_PARENT))
        val body = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), dp(12), dp(14), dp(12))
        }
        body.addView(text("${data["stripTitle"]}", 17f, p.foreground, bold, 1))
        body.addView(text("${data["stripLine"]}", 16f, p.foreground, regular).apply {
            setPadding(0, dp(2), 0, 0)
        })
        row.addView(body, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))
        row.accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
        return row
    }

    private fun bubble(data: Map<String, Any?>, p: Palette): View {
        val frame = FrameLayout(context).apply {
            contentDescription = "${data["describeBubble"]}"
            isClickable = true
            setOnClickListener { opened() }
        }
        val circle = TextView(context).apply {
            text = "${data["code"]}"
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            typeface = bold
            maxLines = 1
            includeFontPadding = false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                setAutoSizeTextTypeUniformWithConfiguration(10, 18, 1, TypedValue.COMPLEX_UNIT_SP)
            } else {
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            }
            setPadding(dp(8), 0, dp(8), 0)
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(if (p.dark) p.surface else p.night)
                setStroke(dp(3), p.accent)
            }
            elevation = dp(6).toFloat()
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }
        frame.addView(circle, FrameLayout.LayoutParams(dp(BUBBLE), dp(BUBBLE)).apply {
            gravity = Gravity.BOTTOM or Gravity.LEFT
        })
        val badge = TextView(context).apply {
            text = "${(data["packages"] as? Number)?.toInt() ?: 0}"
            gravity = Gravity.CENTER
            setTextColor(p.onAccent)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = bold
            includeFontPadding = false
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(p.accent)
            }
            elevation = dp(7).toFloat()
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }
        frame.addView(badge, FrameLayout.LayoutParams(dp(30), dp(30)).apply {
            gravity = Gravity.TOP or Gravity.RIGHT
        })
        enableDrag(frame)
        return frame
    }

    private fun arrival(data: Map<String, Any?>, p: Palette): View {
        val card = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            background = rounded(p.surface, 20, 2, p.accent)
            setPadding(dp(16), dp(6), dp(6), dp(14))
            elevation = dp(8).toFloat()
            isClickable = true
            setOnClickListener { opened() }
            accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
        }
        val header = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        header.addView(ImageView(context).apply {
            setImageResource(R.mipmap.ic_launcher)
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }, LinearLayout.LayoutParams(dp(24), dp(24)))
        header.addView(text("Has llegado", 17f, p.foreground, bold, 1).apply {
            setPadding(dp(8), 0, 0, 0)
        }, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))
        header.addView(text("${data["code"]}", 22f, p.foreground, bold, 1).apply {
            contentDescription = "Parada ${data["code"]}"
        })
        header.addView(ImageButton(context).apply {
            setImageResource(R.drawable.rb_overlay_close)
            setColorFilter(p.muted)
            background = null
            contentDescription = "Cerrar aviso"
            setOnClickListener { hide() }
        }, LinearLayout.LayoutParams(dp(48), dp(48)))
        card.addView(header)

        val grouped = data["grouped"] == true
        if (grouped) {
            card.addView(text("Entregas agrupadas", 14f, p.onAccent, bold, 1).apply {
                background = rounded(p.walk, 8)
                setPadding(dp(10), dp(4), dp(10), dp(4))
            }, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { bottomMargin = dp(8) })
        }
        card.addView(text("${data["countLine"]}", 20f, p.foreground, semiBold).apply {
            setPadding(0, 0, dp(10), 0)
        })
        (data["park"] as? String)?.let { park ->
            val row = LinearLayout(context).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
                setPadding(0, dp(4), 0, 0)
            }
            row.addView(icon(R.drawable.rb_overlay_parking, p.accent, 22))
            row.addView(text(park, 17f, p.foreground, regular, 1).apply { setPadding(dp(6), 0, 0, 0) })
            card.addView(row)
        }
        @Suppress("UNCHECKED_CAST")
        val chips = (data["chips"] as? List<Map<String, Any?>>).orEmpty()
        // Dos por fila: caben con «Texto grande» sin salirse de la tarjeta.
        for (pair in chips.chunked(2)) {
            val row = LinearLayout(context).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, dp(8), dp(10), 0)
            }
            for ((index, chip) in pair.withIndex()) {
                val pill = LinearLayout(context).apply {
                    orientation = LinearLayout.HORIZONTAL
                    gravity = Gravity.CENTER_VERTICAL
                    background = rounded(p.soft, 10)
                    setPadding(dp(10), dp(6), dp(10), dp(6))
                }
                pill.addView(icon(when (chip["icon"]) {
                    "bulky" -> R.drawable.rb_overlay_package
                    "note" -> R.drawable.rb_overlay_note
                    else -> R.drawable.rb_overlay_tag
                }, p.foreground, 18))
                pill.addView(text("${chip["label"]}", 16f, p.foreground, regular, 1).apply {
                    setPadding(dp(6), 0, 0, 0)
                })
                row.addView(pill, LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply { if (index > 0) leftMargin = dp(8) })
            }
            card.addView(row)
        }
        val open = TextView(context).apply {
            text = "Abrir parada"
            gravity = Gravity.CENTER
            setTextColor(p.midnight)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
            typeface = semiBold
            background = rounded(p.volt, 14)
            setCompoundDrawablesRelativeWithIntrinsicBounds(R.drawable.rb_overlay_open, 0, 0, 0)
            compoundDrawablePadding = dp(8)
            compoundDrawablesRelative[0]?.setTint(p.midnight)
            setPadding(dp(16), 0, dp(16), 0)
            minHeight = dp(52)
            isClickable = true
            setOnClickListener { opened() }
        }
        card.addView(open, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply {
            topMargin = dp(12)
            rightMargin = dp(10)
        })
        return card
    }

    /** La burbuja se arrastra; un toque sin arrastrar abre RiderBiz. */
    private fun enableDrag(view: View) {
        val slop = ViewConfiguration.get(context).scaledTouchSlop
        var downX = 0f
        var downY = 0f
        var startX = 0
        var startY = 0
        var dragging = false
        view.setOnTouchListener { touched, event ->
            val placement = touched.layoutParams as? WindowManager.LayoutParams
                ?: return@setOnTouchListener false
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downX = event.rawX
                    downY = event.rawY
                    startX = placement.x
                    startY = placement.y
                    dragging = false
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - downX
                    val dy = event.rawY - downY
                    if (dx * dx + dy * dy > slop * slop) dragging = true
                    if (dragging && touched.isAttachedToWindow) {
                        val area = area()
                        placement.x = (startX + dx.roundToInt()).coerceIn(0, (area.x - placement.width).coerceAtLeast(0))
                        placement.y = (startY + dy.roundToInt()).coerceIn(0, (area.y - placement.height).coerceAtLeast(0))
                        windows.updateViewLayout(touched, placement)
                    }
                }
                MotionEvent.ACTION_UP -> if (!dragging) touched.performClick()
            }
            true
        }
    }

    companion object {
        const val STRIP_MILLIS = 8000L
        const val BUBBLE = 64
    }
}
