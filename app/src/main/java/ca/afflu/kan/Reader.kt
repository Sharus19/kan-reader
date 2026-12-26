package ca.afflu.kan

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Matrix
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import com.googlecode.tesseract.android.TessBaseAPI
import java.io.File

/**
 * Offline text reading with Tesseract 5 ("fast" models for Sinhala, Tamil and English).
 * One engine per language is kept loaded, because loading a model takes a while on an old phone.
 */
class Reader(ctx: Context) {

    data class Result(val text: String, val confidence: Int, val ms: Long)

    /** A checked reading: two looks at the same photo. [safe] means Kan may say it aloud. */
    data class Checked(val text: String, val confidence: Int, val confidence2: Int, val agree: Boolean, val ms: Long,
                       val minConfidence: Int = MIN_CONFIDENCE,
                       /** Some lines were left out because the two reads differed. Kan must say so. */
                       val partial: Boolean = false) {
        val safe: Boolean get() = text.isNotBlank() && agree && confidence >= minConfidence
    }

    private val dataDir: File = File(ctx.filesDir, "ocr")
    private val engines = HashMap<Lang, TessBaseAPI>()

    init {
        copyModels(ctx)
    }

    /** Copy the .traineddata files from the app package to storage Tesseract can read. */
    private fun copyModels(ctx: Context) {
        val tessdata = File(dataDir, "tessdata")
        tessdata.mkdirs()
        for (lang in Lang.entries) {
            val out = File(tessdata, "${lang.tess}.traineddata")
            if (out.exists() && out.length() > 0) continue
            ctx.assets.open("tessdata/${lang.tess}.traineddata").use { input ->
                out.outputStream().use { input.copyTo(it) }
            }
        }
    }

    private fun engine(lang: Lang): TessBaseAPI = engines.getOrPut(lang) {
        val api = TessBaseAPI()
        check(api.init(dataDir.absolutePath, lang.tess)) { "Could not load the ${lang.tess} model" }
        api.setPageSegMode(TessBaseAPI.PageSegMode.PSM_AUTO)
        api
    }

    /**
     * English uses Google's ML Kit reader: offline, free, and much better than Tesseract on photos of
     * bottles and boxes. It has no Sinhala or Tamil, so those stay on Tesseract.
     * Confidence is the mean of ML Kit's per-line confidence, 0 to 100. Call off the main thread.
     */
    private val latin by lazy { TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS) }

    private fun mlkit(bitmap: Bitmap): Result {
        val start = System.nanoTime()
        val text = runCatching { Tasks.await(latin.process(InputImage.fromBitmap(bitmap, 0))) }.getOrNull()
            ?: return Result("", 0, 0)
        val lines = text.textBlocks.flatMap { it.lines }.sortedBy { it.boundingBox?.top ?: 0 }
        val conf = if (lines.isEmpty()) 0 else (lines.map { it.confidence.toDouble() }.average() * 100).toInt()
        val ms = (System.nanoTime() - start) / 1_000_000
        return Result(clean(lines.joinToString("\n") { it.text }), conf, ms)
    }

    @Synchronized
    fun read(bitmap: Bitmap, lang: Lang): Result {
        if (lang == Lang.ENGLISH) return mlkit(bitmap)
        val start = System.nanoTime()
        val api = engine(lang)
        // Black and white, not colour: Tesseract's own colour handling loses light text on strong colours
        // (white on Nivea blue read as nothing in colour, and perfectly in grey).
        api.setImage(grey(bitmap))
        val raw = api.getUTF8Text() ?: ""
        val confidence = api.meanConfidence()
        api.clear()
        val ms = (System.nanoTime() - start) / 1_000_000
        return Result(clean(raw), confidence, ms)
    }

    /**
     * Read twice: the photo as taken, then the same photo at another size. Tesseract's mistakes
     * change with size, so two matching reads with high confidence are much less likely to be wrong.
     * On the benchmark this cut wrongly spoken lines from 7 of 90 to 0 (see docs/OCR_BENCHMARK.md).
     */
    fun readChecked(bitmap: Bitmap, lang: Lang): Checked {
        val first = read(bitmap, lang)
        val bar = minConfidence(lang)
        if (first.text.isBlank() || first.confidence < bar) {
            return Checked(first.text, first.confidence, 0, false, first.ms, bar)
        }
        val second = read(otherSize(bitmap), lang)
        // Keep only the lines both reads saw the same way. One stray mark no longer throws the whole
        // label away, and every line we speak was still read identically twice.
        val kept = agreedLines(first.text, second.text)
        // When nothing agrees, keep the first read (for the log) and mark it unsafe: Kan says "not sure".
        return Checked(kept.ifEmpty { first.text }, first.confidence, second.confidence, kept.isNotEmpty(), first.ms + second.ms, bar,
            partial = kept.isNotEmpty() && leftOut(kept, first.text, second.text))
    }

    /** Warm up a model in the background so the first real read is not slow. */
    fun preload(lang: Lang) {
        synchronized(this) { engine(lang) }
    }

    @Synchronized
    fun close() {
        engines.values.forEach { it.recycle() }
        engines.clear()
    }

    companion object {
        /** Below this confidence on the first read, Kan says "not sure" instead of reading. */
        const val MIN_CONFIDENCE = 80

        /**
         * ML Kit scores its lines lower than Tesseract does (about 76% on clear bottle labels it read
         * perfectly), so English uses a lower bar. The two matching reads still decide what is spoken.
         */
        const val MIN_CONFIDENCE_MLKIT = 65
        fun minConfidence(lang: Lang) = if (lang == Lang.ENGLISH) MIN_CONFIDENCE_MLKIT else MIN_CONFIDENCE

        private val EDGE_MARKS = Regex("^[.,_|'\"`~\\-]+|[.,_|'\"`~\\-]+$")

        /**
         * Keep lines that look like real words and tidy what Tesseract adds:
         * stray marks at word edges ("_", "|", ".."), zero-width non-joiners, and the
         * Sinhala vowel ඖ written as two parts (ඔ + ෟ), which sounds the same.
         */
        fun clean(raw: String): String = raw
            .replace("\u200C", "")
            .replace("\u0D94\u0DDF", "\u0D96")
            .lines()
            .map { line ->
                line.trim().split(Regex("\\s+"))
                    .filter { tok -> tok.any { it.isLetterOrDigit() } }
                    .map { tok -> tok.replace(EDGE_MARKS, "").ifEmpty { tok } }
                    .joinToString(" ")
            }
            .filter { line -> line.count { it.isLetterOrDigit() } >= 2 }
            .joinToString("\n")

        /** Two readings match if they are the same text, ignoring spacing and zero-width joiners. */
        /**
         * Lines of [a] that also appear in [b] (after tidying spaces), in order. Returns "" unless the kept
         * lines hold at least 40% of the letters and digits in [a], so a few lucky fragments of a blurry
         * photo are never spoken.
         */
        fun agreedLines(a: String, b: String): String {
            fun norm(s: String) = s.replace("\u200D", "").split(Regex("\\s+")).filter { it.isNotEmpty() }.joinToString(" ")
            fun count(s: String) = s.count { it.isLetterOrDigit() || Character.getType(it) == Character.NON_SPACING_MARK.toInt() || Character.getType(it) == Character.COMBINING_SPACING_MARK.toInt() }
            val other = b.lines().map(::norm).toHashSet()
            val lines = a.lines().map(::norm).filter { it.isNotEmpty() }
            val kept = lines.filter { it in other && count(it) >= 3 }
            val total = count(lines.joinToString(""))
            val keptCount = count(kept.joinToString(""))
            if (keptCount < 4 || total == 0 || keptCount.toDouble() / total < 0.4) return ""
            return kept.joinToString("\n")
        }

        /**
         * True when either read saw a line that is not in [kept]. A dropped line can be the dose on a
         * medicine box, so Kan says that some of the text was not clear instead of skipping it silently.
         */
        fun leftOut(kept: String, a: String, b: String): Boolean {
            fun norm(s: String) = s.replace("\u200D", "").split(Regex("\\s+")).filter { it.isNotEmpty() }.joinToString(" ")
            val spoken = kept.lines().map(::norm).toHashSet()
            return (a.lines() + b.lines()).map(::norm).any { it.isNotEmpty() && it !in spoken }
        }

        fun same(a: String, b: String): Boolean {
            fun norm(s: String) = s.replace("\u200D", "").split(Regex("\\s+")).filter { it.isNotEmpty() }.joinToString(" ")
            return norm(a) == norm(b)
        }

        fun grey(src: Bitmap): Bitmap {
            val out = Bitmap.createBitmap(src.width, src.height, Bitmap.Config.ARGB_8888)
            val paint = android.graphics.Paint().apply {
                colorFilter = android.graphics.ColorMatrixColorFilter(android.graphics.ColorMatrix().apply { setSaturation(0f) })
            }
            android.graphics.Canvas(out).apply { drawColor(android.graphics.Color.WHITE); drawBitmap(src, 0f, 0f, paint) }
            return out
        }

        /** Small crops get bigger, big photos get smaller, so the second read sees a different picture. */
        fun otherSize(src: Bitmap): Bitmap {
            val f = if (maxOf(src.width, src.height) <= 1400) 1.5f else 0.67f
            return Bitmap.createScaledBitmap(src, (src.width * f).toInt(), (src.height * f).toInt(), true)
        }

        /** Rotate upright and shrink very large photos, which slow Tesseract without helping it. */
        fun prepare(src: Bitmap, rotationDegrees: Int, maxSide: Int = 2000): Bitmap {
            val scale = minOf(1f, maxSide.toFloat() / maxOf(src.width, src.height))
            if (rotationDegrees == 0 && scale >= 1f) return src
            val m = Matrix()
            m.postScale(scale, scale)
            m.postRotate(rotationDegrees.toFloat())
            return Bitmap.createBitmap(src, 0, 0, src.width, src.height, m, true)
        }
    }
}
