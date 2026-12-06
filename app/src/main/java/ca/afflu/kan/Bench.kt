package ca.afflu.kan

import android.content.Context
import android.graphics.BitmapFactory

/**
 * Speed and accuracy test on 24 printed lines shipped with the app (8 each in Sinhala, Tamil and English).
 * Run it once on every phone model we consider buying.
 */
class Bench(private val ctx: Context, private val reader: Reader, private val log: PhaseLog) {

    data class Score(val lang: Lang, val lines: Int, val exact: Int, val charErrorPct: Double, val avgMs: Long)

    fun run(onProgress: (String) -> Unit): List<Score> {
        val rows = ctx.assets.open("bench/expected.tsv").bufferedReader(Charsets.UTF_8).readLines()
            .filter { it.isNotBlank() }
            .map { it.split("\t") }
        val byLang = Lang.entries.associateWith { mutableListOf<Triple<Boolean, Double, Long>>() }

        rows.forEachIndexed { i, (file, tess, _, truth) ->
            val lang = Lang.entries.first { it.tess == tess }
            onProgress("Speed test ${i + 1} of ${rows.size}")
            val bmp = ctx.assets.open("bench/$file").use { BitmapFactory.decodeStream(it) }
            val r = reader.read(bmp, lang)
            val hyp = normalise(r.text)
            val ref = normalise(truth)
            val cer = if (ref.isEmpty()) 0.0 else editDistance(hyp, ref).toDouble() / ref.length
            byLang.getValue(lang).add(Triple(hyp == ref, cer, r.ms))
            log.write("bench", lang, ocrMs = r.ms, totalMs = r.ms, chars = r.text.length, confidence = r.confidence,
                outcome = if (hyp == ref) "exact" else "cer=%.3f".format(cer))
        }

        return byLang.filterValues { it.isNotEmpty() }.map { (lang, list) ->
            Score(
                lang = lang,
                lines = list.size,
                exact = list.count { it.first },
                charErrorPct = 100 * list.map { it.second }.average(),
                avgMs = list.map { it.third }.average().toLong(),
            )
        }
    }

    companion object {
        /** Ignore spacing and zero-width joiners, which do not change how a line sounds. */
        fun normalise(s: String): String = s.replace("‍", "").replace("‌", "").replace(Regex("\\s+"), "")

        fun editDistance(a: String, b: String): Int {
            val prev = IntArray(b.length + 1) { it }
            val cur = IntArray(b.length + 1)
            for (i in 1..a.length) {
                cur[0] = i
                for (j in 1..b.length) {
                    val cost = if (a[i - 1] == b[j - 1]) 0 else 1
                    cur[j] = minOf(cur[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost)
                }
                System.arraycopy(cur, 0, prev, 0, cur.size)
            }
            return prev[b.length]
        }
    }
}
