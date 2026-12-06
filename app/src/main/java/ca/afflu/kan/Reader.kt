package ca.afflu.kan

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Matrix
import com.googlecode.tesseract.android.TessBaseAPI
import java.io.File

/**
 * Offline text reading with Tesseract 5 ("fast" models for Sinhala, Tamil and English).
 * One engine per language is kept loaded, because loading a model takes a while on an old phone.
 */
class Reader(ctx: Context) {

    data class Result(val text: String, val confidence: Int, val ms: Long)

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

    @Synchronized
    fun read(bitmap: Bitmap, lang: Lang): Result {
        val start = System.nanoTime()
        val api = engine(lang)
        api.setImage(bitmap)
        val raw = api.getUTF8Text() ?: ""
        val confidence = api.meanConfidence()
        api.clear()
        val ms = (System.nanoTime() - start) / 1_000_000
        return Result(clean(raw), confidence, ms)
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
        /** Keep lines that look like real words; drop specks Tesseract reads as "|" or "~". */
        fun clean(raw: String): String = raw
            .lines()
            .map { it.trim().replace(Regex("\\s+"), " ") }
            .filter { line -> line.count { it.isLetterOrDigit() } >= 2 }
            .joinToString("\n")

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
