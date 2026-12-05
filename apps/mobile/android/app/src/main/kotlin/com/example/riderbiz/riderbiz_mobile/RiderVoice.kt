package com.example.riderbiz.riderbiz_mobile

import android.content.Context
import android.speech.tts.TextToSpeech
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * RB-RUTA-040 P2: says where the package goes in the van («A 1, 7. Delante
 * izquierda.») with the phone's own text to speech. Only those short phrases
 * are spoken; no recipient data is ever passed to the engine.
 */
class RiderVoice(private val context: Context, messenger: BinaryMessenger) {
    private var engine: TextToSpeech? = null
    private var ready = false
    private var pending: String? = null

    init {
        MethodChannel(messenger, "riderbiz/voice").setMethodCallHandler { call, result ->
            when (call.method) {
                "warmUp" -> { ensure(); result.success(null) }
                "speak" -> {
                    val text = call.argument<String>("text")?.trim().orEmpty()
                    if (text.isNotEmpty() && text.length <= 80) speak(text)
                    result.success(null)
                }
                "stop" -> { engine?.stop(); result.success(null) }
                else -> result.notImplemented()
            }
        }
    }

    private fun ensure() {
        if (engine != null) return
        engine = TextToSpeech(context.applicationContext) { status ->
            ready = status == TextToSpeech.SUCCESS
            if (ready) {
                spanish()
                pending?.let { say(it) }
            }
            pending = null
        }
    }

    private fun speak(text: String) {
        ensure()
        if (ready) say(text) else pending = text
    }

    /** Spanish voice of Spain; another Spanish voice if that one is missing. */
    private fun spanish() {
        val tts = engine ?: return
        val spain = Locale("es", "ES")
        val result = tts.setLanguage(spain)
        if (result == TextToSpeech.LANG_MISSING_DATA || result == TextToSpeech.LANG_NOT_SUPPORTED) {
            tts.setLanguage(Locale("es"))
        }
        tts.voices?.filter { it.locale.language == "es" && !it.isNetworkConnectionRequired }
            ?.minByOrNull { if (it.locale.country == "ES") 0 else 1 }
            ?.let { tts.voice = it }
    }

    private fun say(text: String) {
        val tts = engine ?: return
        if (tts.voice?.locale?.language != "es") spanish()
        tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, "rb-placement")
    }

    fun dispose() {
        engine?.shutdown()
        engine = null
        ready = false
    }
}
