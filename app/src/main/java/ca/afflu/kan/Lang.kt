package ca.afflu.kan

import android.content.Context
import java.util.Locale

/**
 * The three reading languages, and every sentence the phone says in each.
 *
 * The Sinhala and Tamil phrases still need a check by native speakers
 * (see docs/TRANSLATIONS.md). Keep them short: they are heard, not read.
 */
enum class Lang(
    val tess: String,          // Tesseract model name in assets/tessdata
    val locale: Locale,        // text-to-speech voice
    val nameInOwnScript: String,
    val ready: String,
    val reading: String,
    val notSure: String,
    val nothingFound: String,
    val noVoice: String,       // said in English when this language has no voice installed
) {
    ENGLISH(
        tess = "eng",
        locale = Locale.ENGLISH,
        nameInOwnScript = "English",
        ready = "Ready. Press volume up to read.",
        reading = "Reading.",
        notSure = "Not sure. Move a little closer and try again.",
        nothingFound = "No writing found. Try again.",
        noVoice = "",
    ),
    SINHALA(
        tess = "sin",
        locale = Locale("si", "LK"),
        nameInOwnScript = "සිංහල",
        ready = "සූදානම්. කියවීමට හඬ වැඩි කරන බොත්තම ඔබන්න.",
        reading = "කියවමින්.",
        notSure = "විශ්වාස නැත. ටිකක් ළං වී නැවත උත්සාහ කරන්න.",
        nothingFound = "ලියවිල්ලක් හමු නොවීය. නැවත උත්සාහ කරන්න.",
        noVoice = "This phone has no Sinhala voice installed. The text is on the screen.",
    ),
    TAMIL(
        tess = "tam",
        locale = Locale("ta", "IN"),
        nameInOwnScript = "தமிழ்",
        ready = "தயார். படிக்க ஒலி கூட்டும் பொத்தானை அழுத்தவும்.",
        reading = "படிக்கிறது.",
        notSure = "உறுதியாக இல்லை. சற்று அருகில் வந்து மீண்டும் முயற்சிக்கவும்.",
        nothingFound = "எழுத்து எதுவும் கிடைக்கவில்லை. மீண்டும் முயற்சிக்கவும்.",
        noVoice = "This phone has no Tamil voice installed. The text is on the screen.",
    );

    fun next(): Lang = entries[(ordinal + 1) % entries.size]

    companion object {
        private const val PREFS = "kan"
        private const val KEY = "lang"

        fun load(ctx: Context): Lang {
            val saved = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
            return entries.firstOrNull { it.name == saved } ?: ENGLISH
        }

        fun save(ctx: Context, lang: Lang) {
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, lang.name).apply()
        }
    }
}
