package com.example.riderbiz.riderbiz_mobile

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * RB-RUTA-040 P2: says where the package goes in the van («A 1, 7. Delante
 * izquierda.») with the phone's own text to speech, and the next-stop and
 * arrival notices of the route (Danny, 05-12-2026). No recipient name or
 * address is ever passed to the engine.
 *
 * Prueba con Lockito 05-12-2026: the notices (about 90 characters) were over
 * the old 80-character limit and were dropped in silence. They also have to
 * be heard over Google Maps: they go out as navigation guidance and ask for
 * a short audio focus, so Maps and music lower their volume meanwhile.
 */
class RiderVoice(private val context: Context, messenger: BinaryMessenger) {
    private var engine: TextToSpeech? = null
    private var ready = false
    private var pending: String? = null
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private var focus: AudioFocusRequest? = null
    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    init {
        MethodChannel(messenger, "riderbiz/voice").setMethodCallHandler { call, result ->
            when (call.method) {
                "warmUp" -> { ensure(); result.success(null) }
                "speak" -> {
                    val text = call.argument<String>("text")?.trim().orEmpty()
                    if (text.isNotEmpty()) speak(fit(text))
                    result.success(null)
                }
                "stop" -> { engine?.stop(); release(); result.success(null) }
                else -> result.notImplemented()
            }
        }
    }

    private fun ensure() {
        if (engine != null) return
        engine = TextToSpeech(context.applicationContext) { status ->
            ready = status == TextToSpeech.SUCCESS
            if (ready) {
                engine?.setAudioAttributes(attributes)
                engine?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                    override fun onStart(utteranceId: String?) {}
                    override fun onDone(utteranceId: String?) = release()
                    @Deprecated("Deprecated in Java")
                    override fun onError(utteranceId: String?) = release()
                    override fun onError(utteranceId: String?, errorCode: Int) = release()
                    override fun onStop(utteranceId: String?, interrupted: Boolean) = release()
                })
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
        hold()
        tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, "rb-placement")
    }

    /** Short focus: other sound lowers its volume while RiderBiz speaks. */
    private fun hold() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        if (focus != null) return
        val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(attributes)
            .build()
        focus = request
        audio.requestAudioFocus(request)
    }

    private fun release() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        focus?.let { audio.abandonAudioFocusRequest(it) }
        focus = null
    }

    fun dispose() {
        release()
        engine?.shutdown()
        engine = null
        ready = false
    }

    companion object {
        /** Long enough for a notice with two observations. */
        const val MAX_TEXT = 400

        /** A longer text is cut at its last whole sentence, never dropped. */
        fun fit(text: String): String {
            if (text.length <= MAX_TEXT) return text
            val cut = text.lastIndexOf(". ", MAX_TEXT - 1)
            return if (cut > 0) text.substring(0, cut + 1) else text.substring(0, MAX_TEXT)
        }
    }
}
