package ca.afflu.kan

import android.content.Context
import android.speech.tts.TextToSpeech
import java.util.Locale

/**
 * Speech through the phone's own text-to-speech engine.
 *
 * Phase 0 question: which used phones already have offline Sinhala and Tamil voices?
 * Later versions will bundle open voices (Piper models through sherpa-onnx) so every phone speaks all three.
 */
class Speaker(ctx: Context, private val onReady: () -> Unit) : TextToSpeech.OnInitListener {

    private val tts = TextToSpeech(ctx.applicationContext, this)
    var ready = false
        private set

    override fun onInit(status: Int) {
        ready = status == TextToSpeech.SUCCESS
        if (ready) tts.setSpeechRate(0.95f)
        onReady()
    }

    fun hasVoice(lang: Lang): Boolean =
        ready && tts.isLanguageAvailable(lang.locale) >= TextToSpeech.LANG_AVAILABLE

    /** Says [text] in [lang]. Returns false when the phone has no voice for that language. */
    fun say(text: String, lang: Lang, interrupt: Boolean = true): Boolean {
        if (!ready || text.isBlank()) return false
        if (!hasVoice(lang)) return false
        tts.language = lang.locale
        tts.speak(text, if (interrupt) TextToSpeech.QUEUE_FLUSH else TextToSpeech.QUEUE_ADD, null, "kan-${System.nanoTime()}")
        return true
    }

    fun sayEnglish(text: String, interrupt: Boolean = true) {
        if (!ready || text.isBlank()) return
        tts.language = Locale.ENGLISH
        tts.speak(text, if (interrupt) TextToSpeech.QUEUE_FLUSH else TextToSpeech.QUEUE_ADD, null, "kan-${System.nanoTime()}")
    }

    fun stop() {
        if (ready) tts.stop()
    }

    fun shutdown() = tts.shutdown()
}
