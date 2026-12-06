package ca.afflu.kan

import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import kotlin.math.abs

/**
 * Aiming by sound, first version.
 *
 * It watches the camera preview for sharpness (fine detail, which printed text has a lot of)
 * and steadiness. Beeps get faster as the picture gets sharper; when it has been sharp and
 * steady for a moment, the phone takes the photo itself.
 *
 * Phase 0 measures whether this simple rule is good enough, or whether we need a small
 * text-finding model to say "move left" or "move closer".
 */
class Aimer : ImageAnalysis.Analyzer {

    @Volatile var sharpness = 0.0
        private set
    private val recent = ArrayDeque<Double>()

    override fun analyze(image: ImageProxy) {
        try {
            sharpness = measure(image)
            synchronized(recent) {
                recent.addLast(sharpness)
                while (recent.size > 5) recent.removeFirst()
            }
        } finally {
            image.close()
        }
    }

    /** Mean absolute Laplacian over a coarse grid of the brightness plane. Cheap enough for old phones. */
    private fun measure(image: ImageProxy): Double {
        val plane = image.planes[0]
        val buf = plane.buffer
        val rowStride = plane.rowStride
        val w = image.width
        val h = image.height
        val step = 4
        var sum = 0.0
        var n = 0
        var y = step
        while (y < h - step) {
            var x = step
            while (x < w - step) {
                val c = buf.get(y * rowStride + x).toInt() and 0xff
                val l = buf.get(y * rowStride + x - step).toInt() and 0xff
                val r = buf.get(y * rowStride + x + step).toInt() and 0xff
                val u = buf.get((y - step) * rowStride + x).toInt() and 0xff
                val d = buf.get((y + step) * rowStride + x).toInt() and 0xff
                sum += abs(4 * c - l - r - u - d)
                n++
                x += step * 2
            }
            y += step * 2
        }
        return if (n == 0) 0.0 else sum / n
    }

    private val main = Handler(Looper.getMainLooper())
    private var tone: ToneGenerator? = null
    private var guiding = false

    /**
     * Beep while aiming, then call [onReady] with how long aiming took.
     * Gives up waiting after [maxMs] and takes the photo anyway.
     */
    fun guide(maxMs: Long = 3000, onReady: (aimMs: Long) -> Unit) {
        if (tone == null) tone = runCatching { ToneGenerator(AudioManager.STREAM_MUSIC, 70) }.getOrNull()
        guiding = true
        val start = SystemClock.elapsedRealtime()
        var best = 0.0
        synchronized(recent) { recent.clear() }

        val tick = object : Runnable {
            override fun run() {
                if (!guiding) return
                val now = SystemClock.elapsedRealtime()
                val s = sharpness
                if (s > best) best = s
                val window = synchronized(recent) { recent.toList() }
                val steady = window.size >= 4 &&
                    (window.maxOrNull()!! - window.minOrNull()!!) < 0.15 * maxOf(1.0, window.average())
                val sharpEnough = best > 0 && s >= 0.8 * best
                if ((steady && sharpEnough && now - start > 700) || now - start > maxMs) {
                    guiding = false
                    tone?.startTone(ToneGenerator.TONE_PROP_ACK, 120)
                    onReady(now - start)
                    return
                }
                // Faster beeps as the picture sharpens: 600 ms apart when blurry, 120 ms when sharp.
                val ratio = if (best > 0) (s / best).coerceIn(0.0, 1.0) else 0.0
                tone?.startTone(ToneGenerator.TONE_PROP_BEEP, 40)
                main.postDelayed(this, (600 - 480 * ratio).toLong())
            }
        }
        main.post(tick)
    }

    fun cancel() {
        guiding = false
        main.removeCallbacksAndMessages(null)
    }

    fun release() {
        cancel()
        tone?.release()
        tone = null
    }
}
