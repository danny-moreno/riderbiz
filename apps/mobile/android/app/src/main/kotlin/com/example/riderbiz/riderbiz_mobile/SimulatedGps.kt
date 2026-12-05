package com.example.riderbiz.riderbiz_mobile

import android.content.Context
import android.location.Criteria
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.os.SystemClock
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * RB-SIM-003 (Danny, 05-12-2026): only in the simulated workday of a test
 * build. RiderBiz, chosen as «app de ubicación simulada» in Developer
 * options, drives the GPS of the phone along the streets so Maps or Waze
 * follow the same van as RiderBiz. Without that choice Android refuses it
 * (SecurityException) and nothing changes. Never used in a real workday and
 * no position is stored.
 */
class SimulatedGps(context: Context, messenger: BinaryMessenger) {
    private val locations = context.getSystemService(LocationManager::class.java)
    private var active = false

    init {
        MethodChannel(messenger, "riderbiz/sim-gps").setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> result.success(start())
                "push" -> {
                    val lat = call.argument<Double>("lat")
                    val lon = call.argument<Double>("lon")
                    if (lat == null || lon == null || !active) {
                        result.success(false)
                    } else {
                        result.success(push(lat, lon,
                            call.argument<Double>("speed") ?: 0.0,
                            call.argument<Double>("bearing") ?: 0.0))
                    }
                }
                "stop" -> {
                    stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** "started", "not_mock_app" (not chosen in Developer options) or "unavailable". */
    @Suppress("DEPRECATION")
    private fun start(): String {
        val manager = locations ?: return "unavailable"
        if (active) return "started"
        return try {
            try {
                manager.removeTestProvider(LocationManager.GPS_PROVIDER)
            } catch (_: IllegalArgumentException) {
                // No previous test provider.
            }
            manager.addTestProvider(
                LocationManager.GPS_PROVIDER, false, false, false, false, true, true, true,
                Criteria.POWER_LOW, Criteria.ACCURACY_FINE
            )
            manager.setTestProviderEnabled(LocationManager.GPS_PROVIDER, true)
            active = true
            "started"
        } catch (_: SecurityException) {
            "not_mock_app"
        } catch (_: RuntimeException) {
            "unavailable"
        }
    }

    private fun push(lat: Double, lon: Double, speed: Double, bearing: Double): Boolean {
        val manager = locations ?: return false
        return try {
            val location = Location(LocationManager.GPS_PROVIDER).apply {
                latitude = lat
                longitude = lon
                altitude = 450.0
                accuracy = 4f
                this.speed = speed.toFloat()
                this.bearing = bearing.toFloat()
                time = System.currentTimeMillis()
                elapsedRealtimeNanos = SystemClock.elapsedRealtimeNanos()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    bearingAccuracyDegrees = 5f
                    speedAccuracyMetersPerSecond = 0.5f
                    verticalAccuracyMeters = 5f
                }
            }
            manager.setTestProviderLocation(LocationManager.GPS_PROVIDER, location)
            true
        } catch (_: RuntimeException) {
            false
        }
    }

    /** The real GPS comes back. */
    fun stop() {
        if (!active) return
        active = false
        try {
            locations?.setTestProviderEnabled(LocationManager.GPS_PROVIDER, false)
            locations?.removeTestProvider(LocationManager.GPS_PROVIDER)
        } catch (_: RuntimeException) {
            // Already removed.
        }
    }
}
