package ca.afflu.kan

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.HapticFeedbackConstants
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.TextView
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AppCompatActivity
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Kan reader, Phase 0.
 *
 * Volume up: aim by sound, take a photo, read it aloud.
 * Volume down (short press): repeat the last reading.
 * Volume down (hold): switch language: English, Sinhala, Tamil.
 *
 * The screen is for sighted helpers and testers. Everything a user needs is spoken.
 */
class MainActivity : AppCompatActivity() {

    private lateinit var previewView: PreviewView
    private lateinit var statusView: TextView
    private lateinit var resultView: TextView
    private lateinit var infoView: TextView

    private var imageCapture: ImageCapture? = null
    private val work: ExecutorService = Executors.newSingleThreadExecutor()
    private val analysisThread: ExecutorService = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    private lateinit var reader: Reader
    private lateinit var speaker: Speaker
    private lateinit var log: PhaseLog
    private val aimer by lazy { Aimer(this, window.decorView) }

    private var lang = Lang.ENGLISH
    private var busy = false
    private var lastText: String? = null
    @Volatile private var readerReady = false

    // Long press on volume down switches language.
    private var langSwitched = false
    private val switchLanguage = Runnable {
        langSwitched = true
        // A tap felt in the hand, so people know they can let go.
        window.decorView.performHapticFeedback(android.view.HapticFeedbackConstants.LONG_PRESS,
            android.view.HapticFeedbackConstants.FLAG_IGNORE_GLOBAL_SETTING)
        nextLanguage()
    }

    private val askCamera = registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) startCamera() else {
            status("Camera permission is needed to read.")
            speaker.sayEnglish("Kan needs the camera to read. Please allow the camera.")
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        setContentView(R.layout.activity_main)
        previewView = findViewById(R.id.preview)
        statusView = findViewById(R.id.status)
        resultView = findViewById(R.id.result)
        infoView = findViewById(R.id.info)
        findViewById<Button>(R.id.bench).setOnClickListener { runBench() }
        findViewById<Button>(R.id.share).setOnClickListener { shareLog() }
        findViewById<Button>(R.id.read).setOnClickListener { read() }
        findViewById<Button>(R.id.read).setOnLongClickListener { startPractice(interrupt = true); true }
        findViewById<Button>(R.id.repeat).setOnClickListener { repeatLast() }

        lang = Lang.load(this)
        log = PhaseLog(this)
        status("Starting…")
        info("Language: ${lang.nameInOwnScript}")

        speaker = Speaker(this) { main.post { announceReady() } }

        // Copying and loading the reading model takes a few seconds on an old phone: do it off the main thread.
        work.execute {
            reader = Reader(this)
            reader.preload(lang)
            readerReady = true
            main.post { announceReady() }
        }

        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
            startCamera()
        } else {
            askCamera.launch(Manifest.permission.CAMERA)
        }
    }

    private var announced = false
    private fun announceReady() {
        if (announced || !readerReady || !speaker.ready) return
        announced = true
        val prefs = getSharedPreferences("kan", MODE_PRIVATE)
        if (prefs.getBoolean(INTRO_KEY, false)) {
            status(lang.ready)
            say(lang.ready)
        } else {
            // First launch: say how to change language in all three languages, then the walkthrough.
            prefs.edit().putBoolean(INTRO_KEY, true).apply()
            speaker.stop()
            Lang.entries.forEach { speaker.say(it.languageHint, it, interrupt = false) }
            startPractice(interrupt = false)
        }
    }

    /** Carries a version: when the practice changes, everyone gets it once more, even after an update. */
    private val INTRO_KEY = "introDone.v2"

    /** Practice step waiting for the user: 1 = press volume up, 2 = press volume down, 0 = none. */
    private var step = 0

    private fun startPractice(interrupt: Boolean) {
        step = 1
        prompt(interrupt)
    }

    /** Say the current step, after anything already being spoken. */
    private fun prompt(interrupt: Boolean = false) {
        val text = lang.steps[if (step == 0) 2 else step - 1]
        status(text)
        if (!speaker.say(text, lang, interrupt) && lang != Lang.ENGLISH) speaker.sayEnglish(lang.noVoice)
    }

    private fun startCamera() {
        val future = ProcessCameraProvider.getInstance(this)
        future.addListener({
            val provider = future.get()
            val preview = Preview.Builder().build().also { it.setSurfaceProvider(previewView.surfaceProvider) }
            val capture = ImageCapture.Builder()
                .setCaptureMode(ImageCapture.CAPTURE_MODE_MAXIMIZE_QUALITY)
                .build()
            val analysis = ImageAnalysis.Builder()
                .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                .build()
                .also { it.setAnalyzer(analysisThread, aimer) }
            try {
                provider.unbindAll()
                provider.bindToLifecycle(this, CameraSelector.DEFAULT_BACK_CAMERA, preview, capture, analysis)
                imageCapture = capture
            } catch (e: Exception) {
                status("Camera error: ${e.message}")
                speaker.sayEnglish("The camera could not start.")
            }
        }, ContextCompat.getMainExecutor(this))
    }

    // ---------- buttons ----------

    override fun onKeyDown(keyCode: Int, event: KeyEvent): Boolean {
        when (keyCode) {
            KeyEvent.KEYCODE_VOLUME_UP -> {
                if (event.repeatCount == 0) read()
                return true
            }
            KeyEvent.KEYCODE_VOLUME_DOWN -> {
                if (event.repeatCount == 0) {
                    langSwitched = false
                    main.postDelayed(switchLanguage, 700)
                }
                return true
            }
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun onKeyUp(keyCode: Int, event: KeyEvent): Boolean {
        when (keyCode) {
            KeyEvent.KEYCODE_VOLUME_UP -> return true
            KeyEvent.KEYCODE_VOLUME_DOWN -> {
                main.removeCallbacks(switchLanguage)
                if (!langSwitched) repeatLast()
                return true
            }
        }
        return super.onKeyUp(keyCode, event)
    }

    // ---------- reading ----------

    private fun read() {
        if (busy) return
        val capture = imageCapture
        if (!readerReady || capture == null) {
            speaker.sayEnglish("Still starting. Please wait.")
            return
        }
        busy = true
        speaker.stop()
        status(lang.reading)
        val t0 = SystemClock.elapsedRealtime()
        aimer.guide { aimMs -> takePhoto(capture, t0, aimMs) }
    }

    private fun takePhoto(capture: ImageCapture, t0: Long, aimMs: Long) {
        val shot = SystemClock.elapsedRealtime()
        say(lang.reading)
        capture.takePicture(work, object : ImageCapture.OnImageCapturedCallback() {
            override fun onCaptureSuccess(image: ImageProxy) {
                val captureMs = SystemClock.elapsedRealtime() - shot
                val bitmap: Bitmap
                try {
                    bitmap = Reader.prepare(image.toBitmap(), image.imageInfo.rotationDegrees)
                } finally {
                    image.close()
                }
                val result = reader.readChecked(bitmap, lang)
                val total = SystemClock.elapsedRealtime() - t0
                main.post { finish(result, aimMs, captureMs, total) }
            }

            override fun onError(e: ImageCaptureException) {
                main.post {
                    busy = false
                    status("Photo failed: ${e.message}")
                    speaker.sayEnglish("The photo failed. Try again.")
                    log.write("read", lang, aimMs = aimMs, outcome = "photo_error")
                }
            }
        })
    }

    private fun finish(r: Reader.Checked, aimMs: Long, captureMs: Long, totalMs: Long) {
        busy = false
        val outcome = when {
            r.text.isBlank() -> "nothing"
            r.safe && r.partial -> "read_part"
            r.safe -> "read"
            r.confidence < r.minConfidence -> "not_sure"
            else -> "not_sure_disagree"
        }
        log.write("read", lang, aimMs, captureMs, r.ms, totalMs, r.text.length, r.confidence, outcome,
            confidence2 = r.confidence2, agree = r.agree)
        info("Aim ${aimMs} ms · photo ${captureMs} ms · read ${r.ms} ms · confidence ${r.confidence}% / ${r.confidence2}%" +
            if (r.agree) " · reads match" else "")

        // Felt as well as heard: a short confirm when Kan reads, a longer buzz when it holds back.
        window.decorView.performHapticFeedback(
            if (r.safe) HapticFeedbackConstants.VIRTUAL_KEY else HapticFeedbackConstants.LONG_PRESS,
            HapticFeedbackConstants.FLAG_IGNORE_GLOBAL_SETTING)
        when (outcome) {
            "nothing" -> { lastText = lang.nothingFound; status(lang.nothingFound); resultView.text = ""; say(lang.nothingFound) }
            "not_sure", "not_sure_disagree" -> {
                // Safety rule: never read out a guess, and never show it either: a low-vision user could
                // try to read it from the screen. The guess stays in the test log only.
                lastText = lang.notSure
                status(lang.notSure)
                resultView.text = ""
                say(lang.notSure)
            }
            else -> {
                val spoken = if (r.partial) r.text + "\n" + lang.partlyRead else r.text
                lastText = spoken   // Repeat must include the warning too
                status(if (r.partial) lang.partlyRead else lang.nameInOwnScript)
                resultView.text = r.text
                say(spoken)
            }
        }
        if (step == 1) { step = 2; prompt() }
    }

    private fun repeatLast() {
        val text = lastText
        if (text == null) say(lang.ready) else say(text)
        if (step == 2) { step = 0; prompt() }
    }

    private fun nextLanguage() {
        lang = lang.next()
        lastText = null   // the old text is in another language, so the new voice would garble it
        Lang.save(this, lang)
        status(lang.nameInOwnScript)
        info("Language: ${lang.nameInOwnScript}")
        if (!speaker.say(lang.nameInOwnScript, lang)) speaker.sayEnglish("${lang.name.lowercase()}. ${lang.noVoice}")
        work.execute { reader.preload(lang) }
        // While someone is still finding their language on first launch, walk them through in each one they pick.
        if (step > 0) prompt()   // during practice, say the current step again in the new language
    }

    /** Speak in the current language, or explain in English when the phone has no voice for it. */
    private fun say(text: String) {
        if (!speaker.say(text, lang) && lang != Lang.ENGLISH) speaker.sayEnglish(lang.noVoice)
    }

    // ---------- tester tools ----------

    private fun runBench() {
        if (busy || !readerReady) return
        busy = true
        speaker.sayEnglish("Running the speed test. This takes about a minute.")
        work.execute {
            val scores = Bench(this, reader, log).run { msg -> main.post { status(msg) } }
            val summary = scores.joinToString("\n") {
                "${it.lang.nameInOwnScript}: ${it.exact}/${it.lines} exact, ${"%.1f".format(it.charErrorPct)}% char errors, ${it.avgMs} ms per line"
            }
            main.post {
                busy = false
                status("Speed test done")
                resultView.text = summary
                val slowest = scores.maxOfOrNull { it.avgMs } ?: 0
                speaker.sayEnglish("Speed test done. Slowest language takes $slowest milliseconds per line.")
            }
        }
    }

    private fun shareLog() {
        val uri = FileProvider.getUriForFile(this, "$packageName.files", log.file)
        val send = Intent(Intent.ACTION_SEND)
            .setType("text/csv")
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        startActivity(Intent.createChooser(send, "Share Kan test log"))
    }

    private fun status(text: String) { statusView.text = text }
    private fun info(text: String) { infoView.text = text; infoView.visibility = View.VISIBLE }

    override fun onDestroy() {
        super.onDestroy()
        aimer.release()
        speaker.shutdown()
        work.execute { if (readerReady) reader.close() }
        work.shutdown()
        analysisThread.shutdown()
    }

}
