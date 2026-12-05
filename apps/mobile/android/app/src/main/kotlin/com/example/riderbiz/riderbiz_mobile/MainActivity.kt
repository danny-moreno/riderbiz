package com.example.riderbiz.riderbiz_mobile

import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Point
import android.graphics.drawable.GradientDrawable
import android.location.Address
import android.location.Geocoder
import java.util.Locale
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.ViewConfiguration
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.ImageButton
import android.widget.ImageView
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    private var expenseDocuments: ExpenseDocuments? = null
    private var ambientLight: AmbientLight? = null
    private var riderVoice: RiderVoice? = null
    private var bubble: ImageButton? = null
    private var mapsOverlay: MapsOverlay? = null
    private var simulatedGps: SimulatedGps? = null
    private var navigatorAudio: NavigatorAudio? = null
    private val overlays: WindowManager
        get() = checkNotNull(applicationContext.getSystemService(WindowManager::class.java))

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        LabelLayoutChannel.register(flutterEngine.dartExecutor.binaryMessenger)
        // ADR-003 §26.1: datos de la jornada cifrados con clave del Keystore.
        DataVault(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        ambientLight = AmbientLight(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        riderVoice = RiderVoice(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "riderbiz/stop-address")
            .setMethodCallHandler { call, result ->
                if (call.method != "resolve") {
                    result.notImplemented()
                } else {
                    val query = listOf("address", "cp", "locality", "country")
                        .map { call.argument<String>(it)?.trim().orEmpty() }
                    if (query.any { it.isEmpty() || it.length > 180 } || !Geocoder.isPresent()) {
                        result.success(emptyList<Any>())
                    } else {
                        resolveAddress(query.joinToString(", "), result)
                    }
                }
            }
        expenseDocuments = ExpenseDocuments(this, flutterEngine.dartExecutor.binaryMessenger)
        // RB-SIM-003: GPS simulado de la jornada simulada (solo builds de pruebas).
        simulatedGps = SimulatedGps(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        // Danny, 05-12-2026: el aviso de llegada espera a que calle el navegador.
        navigatorAudio = NavigatorAudio(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        // RB-NAV-002: avisos encima de Maps. Tocar la tarjeta trae RiderBiz al frente.
        mapsOverlay = MapsOverlay(applicationContext, flutterEngine.dartExecutor.binaryMessenger) {
            startActivity(Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or Intent.FLAG_ACTIVITY_SINGLE_TOP))
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "riderbiz/bubble")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "minimize" -> result.success(minimize())
                    "openPermissionSettings" -> {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                    Uri.parse("package:$packageName"))
                            )
                            result.success(null)
                        } catch (exception: RuntimeException) {
                            result.error("bubble_settings", "No se pudieron abrir los ajustes.", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun resolveAddress(query: String, result: MethodChannel.Result) {
        val coder = Geocoder(applicationContext, Locale.forLanguageTag("es-ES"))
        fun finish(rows: List<Address>) {
            val values = rows.filter { it.hasLatitude() && it.hasLongitude() }.map {
                mapOf("road" to it.thoroughfare, "house" to it.subThoroughfare,
                    "cp" to it.postalCode, "country" to it.countryCode, "locality" to it.locality,
                    "lat" to it.latitude, "lon" to it.longitude)
            }
            runOnUiThread { if (!isDestroyed) result.success(values) }
        }
        if (Build.VERSION.SDK_INT >= 33) {
            try {
                coder.getFromLocationName(query, 8, object : Geocoder.GeocodeListener {
                    override fun onGeocode(addresses: MutableList<Address>) = finish(addresses)
                    override fun onError(errorMessage: String?) = finish(emptyList())
                })
            } catch (_: RuntimeException) {
                finish(emptyList())
            }
        } else {
            Thread {
                val matches = try {
                    coder.getFromLocationName(query, 8).orEmpty()
                } catch (_: Exception) {
                    emptyList()
                }
                finish(matches)
            }.start()
        }
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density + .5f).toInt()

    @Suppress("DEPRECATION")
    private fun bubbleArea(): Point {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val metrics = overlays.maximumWindowMetrics
            val insets = metrics.windowInsets.getInsetsIgnoringVisibility(
                WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout()
            )
            return Point(
                metrics.bounds.width() - insets.left - insets.right,
                metrics.bounds.height() - insets.top - insets.bottom
            )
        }
        return Point().also { overlays.defaultDisplay.getSize(it) }
    }

    private fun enableBubbleDrag(icon: ImageButton, placement: WindowManager.LayoutParams) {
        val touchSlop = ViewConfiguration.get(icon.context).scaledTouchSlop
        var downX = 0f
        var downY = 0f
        var startX = 0
        var startY = 0
        var maxX = 0
        var maxY = 0
        var dragging = false
        var cancelled = false

        icon.setOnTouchListener { view, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downX = event.rawX
                    downY = event.rawY
                    startX = placement.x
                    startY = placement.y
                    val area = bubbleArea()
                    maxX = (area.x - placement.width).coerceAtLeast(0)
                    maxY = (area.y - placement.height).coerceAtLeast(0)
                    dragging = false
                    cancelled = false
                    view.isPressed = true
                }
                MotionEvent.ACTION_MOVE, MotionEvent.ACTION_UP -> {
                    if (!cancelled) {
                        val dx = event.rawX - downX
                        val dy = event.rawY - downY
                        if (dx * dx + dy * dy > touchSlop * touchSlop) {
                            dragging = true
                            view.isPressed = false
                        }
                        if (dragging && view.isAttachedToWindow) {
                            val x = (startX + dx.roundToInt()).coerceIn(0, maxX)
                            val y = (startY + dy.roundToInt()).coerceIn(0, maxY)
                            if (x != placement.x || y != placement.y) {
                                placement.x = x
                                placement.y = y
                                overlays.updateViewLayout(view, placement)
                            }
                        }
                    }
                    if (event.actionMasked == MotionEvent.ACTION_UP) {
                        view.isPressed = false
                        if (!cancelled && !dragging) view.performClick()
                    }
                }
                MotionEvent.ACTION_POINTER_DOWN, MotionEvent.ACTION_CANCEL -> {
                    cancelled = true
                    view.isPressed = false
                }
            }
            true
        }
    }

    private fun minimize(): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || isFinishing) return "unavailable"
        if (!Settings.canDrawOverlays(this)) return "permission_required"
        if (bubble != null) return "minimized"
        val icon = ImageButton(this).apply {
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.rgb(9, 23, 57))
                setStroke(dp(2), Color.rgb(185, 242, 39))
            }
            clipToOutline = true
            contentDescription = "Volver a RiderBiz"
            scaleType = ImageView.ScaleType.FIT_CENTER
            setPadding(dp(8), dp(8), dp(8), dp(8))
            setImageResource(R.mipmap.ic_launcher)
            setOnClickListener {
                val intent = Intent(this@MainActivity, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                try {
                    startActivity(intent)
                } catch (_: RuntimeException) {
                    // Keep the bubble available for a retry.
                }
            }
        }
        val size = dp(56)
        val area = bubbleArea()
        val placement = WindowManager.LayoutParams(
            size, size, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.LEFT
            x = (area.x - size - dp(12)).coerceAtLeast(0)
            y = (area.y - size).coerceAtLeast(0) / 2
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                setFitInsetsTypes(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                setFitInsetsIgnoringVisibility(true)
            }
        }
        enableBubbleDrag(icon, placement)
        return try {
            overlays.addView(icon, placement)
            bubble = icon
            if (moveTaskToBack(true)) {
                "minimized"
            } else {
                removeBubble()
                "unavailable"
            }
        } catch (_: RuntimeException) {
            removeBubble()
            "unavailable"
        }
    }

    private fun removeBubble() {
        val current = bubble ?: return
        bubble = null
        try {
            overlays.removeViewImmediate(current)
        } catch (_: IllegalArgumentException) {
            // The window was already removed by Android.
        }
    }

    override fun onResume() {
        super.onResume()
        removeBubble()
        // RiderBiz delante: nada encima de su propia pantalla.
        mapsOverlay?.hide()
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (expenseDocuments?.onActivityResult(requestCode, resultCode, data) == true) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onPause() {
        ambientLight?.stop()
        super.onPause()
    }

    override fun onDestroy() {
        ambientLight?.stop()
        riderVoice?.dispose()
        riderVoice = null
        expenseDocuments?.dispose()
        expenseDocuments = null
        removeBubble()
        mapsOverlay?.hide()
        mapsOverlay = null
        simulatedGps?.stop()
        simulatedGps = null
        navigatorAudio?.dispose()
        navigatorAudio = null
        super.onDestroy()
    }
}
