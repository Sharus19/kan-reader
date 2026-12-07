package ca.afflu.kan

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log
import com.k2fsa.sherpa.onnx.OfflineTts
import com.k2fsa.sherpa.onnx.OfflineTtsConfig
import com.k2fsa.sherpa.onnx.OfflineTtsModelConfig
import com.k2fsa.sherpa.onnx.OfflineTtsVitsModelConfig
import java.io.File
import java.util.Locale
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger

/**
 * Speech. Uses the phone's own voice when it has one for the language. Sinhala falls back to Dilu,
 * an open Sinhala voice (MIT, chaturadilan/dilu-tts) bundled in the app and run offline with
 * sherpa-onnx, because most phones have no Sinhala voice.
 *
 * Everything goes through one queue so lines from both engines come out in order. A new line with
 * interrupt = true clears the queue and stops whatever is playing.
 */
class Speaker(ctx: Context, private val onReady: () -> Unit) : TextToSpeech.OnInitListener {

    private val app = ctx.applicationContext
    private val tts = TextToSpeech(app, this)
    private val queue = Executors.newSingleThreadExecutor()
    private val generation = AtomicInteger()
    private val doneLatches = HashMap<String, CountDownLatch>()
    @Volatile private var track: AudioTrack? = null
    @Volatile private var dilu: OfflineTts? = null

    var ready = false
        private set

    /** The bundled Sinhala voice is in this build (it is fetched at build time). */
    private val hasDilu: Boolean = runCatching { app.assets.list("voices/si")?.contains("model.onnx") == true }.getOrDefault(false)

    override fun onInit(status: Int) {
        ready = status == TextToSpeech.SUCCESS
        if (ready) {
            tts.setSpeechRate(0.95f)
            tts.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(id: String) {}
                override fun onDone(id: String) = release(id)
                @Deprecated("Deprecated in Java") override fun onError(id: String) = release(id)
                override fun onStop(id: String, interrupted: Boolean) = release(id)
            })
        }
        if (hasDilu) queue.execute { loadDilu() }   // warm up off the main thread
        onReady()
    }

    private fun release(id: String) { synchronized(doneLatches) { doneLatches.remove(id) }?.countDown() }

    private fun systemHas(lang: Lang) = ready && tts.isLanguageAvailable(lang.locale) >= TextToSpeech.LANG_AVAILABLE

    /** True when Kan can speak this language: the phone's own voice, or the bundled Sinhala voice. */
    fun hasVoice(lang: Lang): Boolean = systemHas(lang) || (lang == Lang.SINHALA && hasDilu)

    /** Says [text] in [lang]. Returns false when there is no voice for that language. */
    fun say(text: String, lang: Lang, interrupt: Boolean = true): Boolean {
        if (text.isBlank()) return false
        return when {
            systemHas(lang) -> { enqueue(interrupt) { speakSystem(text, lang.locale, it) }; true }
            lang == Lang.SINHALA && hasDilu -> { enqueue(interrupt) { speakDilu(text, it) }; true }
            else -> false
        }
    }

    fun sayEnglish(text: String, interrupt: Boolean = true) {
        if (!ready || text.isBlank()) return
        enqueue(interrupt) { speakSystem(text, Locale.ENGLISH, it) }
    }

    fun stop() {
        generation.incrementAndGet()
        haltNow()
    }

    fun shutdown() {
        stop()
        queue.shutdownNow()
        tts.shutdown()
        dilu?.release()
    }

    // --- queue ---

    private fun enqueue(interrupt: Boolean, job: (Int) -> Unit) {
        val gen = if (interrupt) generation.incrementAndGet().also { haltNow() } else generation.get()
        queue.execute { if (gen == generation.get()) job(gen) }
    }

    private fun haltNow() {
        if (ready) tts.stop()
        track?.let { runCatching { it.pause(); it.flush() } }
        synchronized(doneLatches) { doneLatches.values.toList().also { doneLatches.clear() } }.forEach { it.countDown() }
    }

    /** Phone voice: speak and wait until it finishes, so the queue keeps its order. */
    private fun speakSystem(text: String, locale: Locale, gen: Int) {
        val id = "kan-${System.nanoTime()}"
        val done = CountDownLatch(1)
        synchronized(doneLatches) { doneLatches[id] = done }
        tts.language = locale
        tts.speak(text, TextToSpeech.QUEUE_ADD, null, id)
        // Wait for this line (a generous cap so a lost callback can never block the queue for long).
        done.await(5L + text.length / 8L, TimeUnit.SECONDS)
    }

    /** For the on-device test: synthesize Sinhala with Dilu and return seconds of audio (0 when it fails). */
    fun synthesizeSinhalaForTest(text: String): Double {
        val engine = loadDilu() ?: return 0.0
        val audio = engine.generate(text = text, sid = 0, speed = 0.95f)
        return if (audio.sampleRate > 0) audio.samples.size.toDouble() / audio.sampleRate else 0.0
    }

    // --- Dilu (bundled Sinhala) ---

    private fun loadDilu(): OfflineTts? {
        dilu?.let { return it }
        return runCatching {
            // espeak-ng needs real files, so copy its data out of the APK once.
            val data = File(app.filesDir, "voices/si/espeak-ng-data")
            val stamp = File(data, ".copied-v1")
            if (!stamp.exists()) { copyAssetDir("voices/si/espeak-ng-data", data); stamp.writeText("ok") }
            val config = OfflineTtsConfig(
                model = OfflineTtsModelConfig(
                    vits = OfflineTtsVitsModelConfig(
                        model = "voices/si/model.onnx",
                        tokens = "voices/si/tokens.txt",
                        dataDir = data.absolutePath,
                    ),
                    numThreads = 2,
                    debug = false,
                    provider = "cpu",
                ),
            )
            OfflineTts(assetManager = app.assets, config = config).also { dilu = it }
        }.onFailure { Log.e("Kan", "Sinhala voice failed to load", it) }.getOrNull()
    }

    private fun copyAssetDir(from: String, to: File) {
        val names = app.assets.list(from) ?: return
        if (names.isEmpty()) {
            to.parentFile?.mkdirs()
            app.assets.open(from).use { input -> to.outputStream().use { input.copyTo(it) } }
            return
        }
        to.mkdirs()
        for (n in names) copyAssetDir("$from/$n", File(to, n))
    }

    private fun speakDilu(text: String, gen: Int) {
        val engine = loadDilu() ?: return
        // Sentence by sentence, so the first words start quickly on slow phones.
        for (part in text.split(Regex("(?<=[.!?\\n])\\s+")).filter { it.isNotBlank() }) {
            if (gen != generation.get()) return
            val audio = engine.generate(text = part, sid = 0, speed = 0.95f)
            if (gen != generation.get() || audio.samples.isEmpty()) return
            play(audio.samples, audio.sampleRate, gen)
        }
    }

    private fun play(samples: FloatArray, rate: Int, gen: Int) {
        val t = track?.takeIf { it.sampleRate == rate } ?: AudioTrack.Builder()
            .setAudioAttributes(AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build())
            .setAudioFormat(AudioFormat.Builder()
                .setEncoding(AudioFormat.ENCODING_PCM_FLOAT)
                .setSampleRate(rate)
                .setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
            .setBufferSizeInBytes(AudioTrack.getMinBufferSize(rate, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_FLOAT) * 4)
            .setTransferMode(AudioTrack.MODE_STREAM)
            .build().also { old -> track?.release(); track = old }
        t.play()
        var i = 0
        while (i < samples.size && gen == generation.get()) {
            val n = t.write(samples, i, minOf(4096, samples.size - i), AudioTrack.WRITE_BLOCKING)
            if (n <= 0) break
            i += n
        }
        if (gen == generation.get()) {
            // Let the tail of the buffer play out before the next line.
            Thread.sleep(150)
        }
    }
}
