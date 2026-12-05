package com.example.riderbiz.riderbiz_mobile

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.AudioPlaybackConfiguration
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Danny, 05-12-2026: the arrival notice waits 5 s after the navigator's own
 * «has llegado». Android tells any app, with no permission, which kinds of
 * sound are playing (navigation guidance, music…), never what is said nor
 * which app plays it. RiderBiz only reads whether a navigation guidance is
 * playing now and how long ago the last one ended. Nothing is stored.
 */
class NavigatorAudio(context: Context, messenger: BinaryMessenger) {
    private val audio = context.getSystemService(AudioManager::class.java)
    private var active = false
    private var endedAt = -1L
    private var callback: Any? = null

    init {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && audio != null) {
            val cb = object : AudioManager.AudioPlaybackCallback() {
                override fun onPlaybackConfigChanged(configs: MutableList<AudioPlaybackConfiguration>) {
                    update(configs)
                }
            }
            audio.registerAudioPlaybackCallback(cb, Handler(Looper.getMainLooper()))
            callback = cb
            update(audio.activePlaybackConfigurations)
        }
        MethodChannel(messenger, "riderbiz/navigator-audio").setMethodCallHandler { call, result ->
            when (call.method) {
                "state" -> result.success(mapOf(
                    "available" to (callback != null),
                    "active" to active,
                    "sinceEndMs" to if (endedAt < 0) -1L else SystemClock.elapsedRealtime() - endedAt,
                ))
                else -> result.notImplemented()
            }
        }
    }

    private fun update(configs: List<AudioPlaybackConfiguration>) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val now = configs.any {
            it.audioAttributes.usage == AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE
        }
        if (active && !now) endedAt = SystemClock.elapsedRealtime()
        active = now
    }

    fun dispose() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            (callback as? AudioManager.AudioPlaybackCallback)?.let { audio?.unregisterAudioPlaybackCallback(it) }
        }
        callback = null
    }
}
