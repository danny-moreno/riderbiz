package com.example.riderbiz.riderbiz_mobile

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Ambient light for the reader's automatic torch (Danny, 25/11/2026): the
 * image brightness alone misses dim light, because auto exposure brightens a
 * noisy image. The light sensor needs no permission and gives no personal
 * data; it only runs while the reader asks for it.
 */
class AmbientLight(context: Context, messenger: BinaryMessenger) : SensorEventListener {
    private val sensors = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager?
    private val light = sensors?.getDefaultSensor(Sensor.TYPE_LIGHT)
    @Volatile private var lux: Float? = null
    private var running = false

    init {
        MethodChannel(messenger, "riderbiz/ambient-light").setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> { start(); result.success(light != null) }
                "stop" -> { stop(); result.success(null) }
                "lux" -> result.success(lux?.toDouble())
                else -> result.notImplemented()
            }
        }
    }

    fun start() {
        if (running || light == null) return
        running = sensors?.registerListener(this, light, SensorManager.SENSOR_DELAY_NORMAL) == true
    }

    fun stop() {
        if (!running) return
        sensors?.unregisterListener(this)
        running = false
        lux = null
    }

    override fun onSensorChanged(event: SensorEvent) {
        lux = event.values.firstOrNull()
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
