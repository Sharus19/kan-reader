package ca.afflu.kan

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.os.Build
import android.speech.tts.TextToSpeech
import android.util.Log
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.json.JSONArray
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File
import java.text.Normalizer
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.random.Random

/**
 * Runs Kan's real reading code (Reader.readChecked: two reads, 80% rule) on a device or emulator.
 * Inputs: bench/testset (rendered lines) plus any real photos in bench/photos with photos.tsv,
 * plus blank pictures that must never be read aloud.
 * Writes a Markdown summary to logcat (tag KANBENCH) and to the app's files folder.
 */
@RunWith(AndroidJUnit4::class)
class ReaderOnDeviceTest {

    private val inst = InstrumentationRegistry.getInstrumentation()
    private val testAssets = inst.context.assets
    private val app = inst.targetContext

    private data class Item(val name: String, val lang: Lang, val level: String, val truth: String, val bmp: Bitmap)
    private data class Row(val item: Item, val text: String, val conf: Int, val conf2: Int, val agree: Boolean, val spoken: Boolean, val exact: Boolean, val ms: Long)

    private fun norm(s: String) = Normalizer.normalize(s, Normalizer.Form.NFC)
        .replace("‍", "").replace("‌", "").split(Regex("\\s+")).filter { it.isNotEmpty() }.joinToString(" ")

    private fun langOf(code: String) = when (code) { "si", "sin" -> Lang.SINHALA; "ta", "tam" -> Lang.TAMIL; else -> Lang.ENGLISH }

    private fun load(): List<Item> {
        val items = mutableListOf<Item>()
        val truth = JSONArray(testAssets.open("testset/truth.json").bufferedReader().readText())
        for (i in 0 until truth.length()) {
            val o = truth.getJSONObject(i)
            val bmp = testAssets.open("testset/" + o.getString("file")).use { BitmapFactory.decodeStream(it) }
            items += Item(o.getString("file"), langOf(o.getString("lang")), o.getString("level"), o.getString("text"), bmp)
        }
        // Real photos: bench/photos/photos.tsv with lines "file<TAB>lang<TAB>expected text"
        val photoList = runCatching { testAssets.open("photos/photos.tsv").bufferedReader().readLines() }.getOrDefault(emptyList())
        for (line in photoList) {
            val f = line.split("\t"); if (f.size < 3 || line.startsWith("#")) continue
            val bmp = testAssets.open("photos/" + f[0]).use { BitmapFactory.decodeStream(it) } ?: continue
            items += Item(f[0], langOf(f[1]), "photo", f[2], Reader.prepare(bmp, 0))
        }
        val rnd = Random(7)
        for (k in 0 until 6) {
            val b = Bitmap.createBitmap(600, 120, Bitmap.Config.ARGB_8888)
            val noise = if (k % 3 == 0) 0 else if (k % 3 == 1) 18 else 35
            for (x in 0 until 600) for (y in 0 until 120) {
                val v = (235 + (if (noise == 0) 0 else rnd.nextInt(-noise, noise + 1))).coerceIn(0, 255)
                b.setPixel(x, y, Color.rgb(v, v, v))
            }
            items += Item("blank_$k", Lang.entries[k % 3], "blank", "", b)
        }
        return items
    }

    private fun voices(): String {
        val latch = CountDownLatch(1)
        var ok = false
        val tts = TextToSpeech(app) { ok = it == TextToSpeech.SUCCESS; latch.countDown() }
        latch.await(20, TimeUnit.SECONDS)
        val out = if (!ok) "Text-to-speech did not start" else Lang.entries.joinToString("; ") { l ->
            val s = tts.isLanguageAvailable(l.locale)
            "${l.name.lowercase()}: " + if (s >= TextToSpeech.LANG_AVAILABLE) "voice available" else "no voice"
        } + " (engine ${tts.defaultEngine})"
        tts.shutdown()
        return out
    }

    @Test
    fun readAllAndReport() {
        val reader = Reader(app)
        val items = load()
        val rows = items.map { it ->
            val t0 = System.nanoTime()
            val r = reader.readChecked(it.bmp, it.lang)
            val ms = (System.nanoTime() - t0) / 1_000_000
            Row(it, r.text, r.confidence, r.confidence2, r.agree, r.safe, norm(r.text) == norm(it.truth), ms)
        }
        val real = realPhotos(reader)
        reader.close()

        val md = StringBuilder()
        md.append("# Kan on an Android device\n\n")
        md.append("Device: ${Build.MANUFACTURER} ${Build.MODEL}, Android ${Build.VERSION.RELEASE} (API ${Build.VERSION.SDK_INT}), ${Build.SUPPORTED_ABIS.joinToString()}\n\n")
        md.append("Voices: ${voices()}\n\n")
        md.append("Rule: speak only when Tesseract is at least ${Reader.MIN_CONFIDENCE}% confident and a second read at another size matches.\n\n")
        md.append("| Language | Pictures | Count | Read aloud correctly | Read aloud wrongly | Held back (\"not sure\") | ms per picture |\n|---|---|---:|---:|---:|---:|---:|\n")
        for (lang in Lang.entries) for (level in listOf("clean", "mild", "hard", "photo", "blank")) {
            val g = rows.filter { it.item.lang == lang && it.item.level == level }
            if (g.isEmpty()) continue
            md.append("| ${lang.name.lowercase()} | $level | ${g.size} | ${g.count { it.spoken && it.exact }} | ${g.count { it.spoken && !it.exact }} | ${g.count { !it.spoken }} | ${g.map { it.ms }.average().toInt()} |\n")
        }
        val wrong = rows.filter { it.spoken && !it.exact }
        md.append("\n**Total:** ${rows.count { it.spoken && it.exact }} read correctly, ${wrong.size} read wrongly, ${rows.count { !it.spoken }} held back, out of ${rows.size}.\n\n")
        if (wrong.isNotEmpty()) {
            md.append("Wrongly spoken:\n\n")
            wrong.forEach { md.append("- ${it.item.name}: expected `${it.item.truth}`, said `${it.text.replace("\n", " ")}` (${it.conf}% / ${it.conf2}%)\n") }
        }
        md.append(real)
        val report = md.toString()
        File(app.filesDir, "kan-device-report.md").writeText(report)
        report.lines().forEach { Log.i("KANBENCH", it) }

        // The safety rule must hold: never read a blank picture aloud.
        assertTrue("A blank picture was read aloud", rows.none { it.item.level == "blank" && it.spoken })
    }

    /** A line that only one read saw must never vanish silently: it could be the dose. */
    @Test
    fun leftOutLinesAreReported() {
        val a = "Paracetamol\n500 mg tablets\nTake 2 every 6 hours"
        val b = "Paracetamol\n500 mg tablets\nTake 7 every 6 hours"
        val kept = Reader.agreedLines(a, b)
        assertTrue("The unclear dose was kept", !kept.contains("every"))
        assertTrue("The missing dose was not reported", Reader.leftOut(kept, a, b))
        assertTrue("A line only the second read saw was not reported", Reader.leftOut("Paracetamol", "Paracetamol", "Paracetamol\n10 mg"))
        assertTrue("A full reading was called partial", !Reader.leftOut(Reader.agreedLines(a, a), a, a))
    }

    /** Kan promises it cannot send anything anywhere. */
    @Test
    fun appHasNoInternetPermission() {
        val asked = app.packageManager.getPackageInfo(app.packageName, android.content.pm.PackageManager.GET_PERMISSIONS)
            .requestedPermissions.orEmpty().toList()
        assertTrue("Network permission found: $asked", asked.none { it.endsWith(".INTERNET") || it.endsWith(".ACCESS_NETWORK_STATE") })
    }

    @Test
    fun bundledSinhalaVoiceSpeaks() {
        val ctx = InstrumentationRegistry.getInstrumentation().targetContext
        val speaker = Speaker(ctx) {}
        val t0 = System.nanoTime()
        val seconds = speaker.synthesizeSinhalaForTest("විශ්වාස නැත. ටිකක් ළං වී නැවත උත්සාහ කරන්න.")
        val ms = (System.nanoTime() - t0) / 1_000_000
        android.util.Log.i("KANBENCH", "Sinhala voice (Dilu): %.1f s of speech in %d ms".format(seconds, ms))
        speaker.shutdown()
        assertTrue("The bundled Sinhala voice produced no speech", seconds > 1.0)
    }

    /** Real phone photos (bench/real): what Kan would say, and which key phrases it got. */
    private fun realPhotos(reader: Reader): String {
        val truth = runCatching { JSONArray(testAssets.open("real/truth.json").bufferedReader().readText()) }.getOrNull() ?: return "\nReal photos: missing\n"
        val md = StringBuilder("\n## Real photos\n\n")
        for (i in 0 until truth.length()) {
            val o = truth.getJSONObject(i)
            val bmp = testAssets.open("real/" + o.getString("file")).use { BitmapFactory.decodeStream(it) } ?: continue
            val c = reader.readChecked(bmp, langOf(o.getString("lang")))
            val keys = o.getJSONArray("key").let { a -> (0 until a.length()).map { a.getString(it) } }
            val hit = keys.count { c.safe && norm(c.text).contains(norm(it), ignoreCase = true) }
            val said = if (c.safe) c.text.replace("\n", " / ") + (if (c.partial) " [+ some text was not clear]" else "") else "(not sure)"
            md.append("- ${o.getString("file")}: $hit/${keys.size} key phrases. Said: `$said` (${c.confidence}% / ${c.confidence2}%)\n")
        }
        return md.toString()
    }
}
