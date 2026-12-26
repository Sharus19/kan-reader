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
    val partlyRead: String,    // after a reading that left out unclear lines (native check pending)
    val nothingFound: String,
    val noVoice: String,       // said in English when this language has no voice installed
    val languageHint: String,  // first launch: said in all three languages
    val steps: List<String>,   // first-launch practice, one step at a time (native check pending)
) {
    ENGLISH(
        tess = "eng",
        locale = Locale.ENGLISH,
        nameInOwnScript = "English",
        ready = "Ready. Press volume up to read.",
        reading = "Reading.",
        notSure = "Not sure. Move a little closer and try again.",
        partlyRead = "Some of the text was not clear. Move a little closer and try again.",
        nothingFound = "No writing found. Try again.",
        noVoice = "",
        languageHint = "To change language, hold volume down.",
        steps = listOf(
            "Welcome to Kan. Kan reads writing aloud. Let's practise. Hold a label a hand's width from the back camera, then press volume up.",
            "Well done. Press volume down to hear it again.",
            "You're ready. If Kan is not sure, it says so. Then move a little closer and try again. To hear these steps again, hold the Read button.",
        ),
    ),
    SINHALA(
        tess = "sin",
        locale = Locale("si", "LK"),
        nameInOwnScript = "සිංහල",
        ready = "සූදානම්. කියවීමට හඬ වැඩි කරන බොත්තම ඔබන්න.",
        reading = "කියවමින්.",
        notSure = "විශ්වාස නැත. ටිකක් ළං වී නැවත උත්සාහ කරන්න.",
        partlyRead = "සමහර පේළි පැහැදිලි නැත. ටිකක් ළං වී නැවත උත්සාහ කරන්න.",
        nothingFound = "ලියවිල්ලක් හමු නොවීය. නැවත උත්සාහ කරන්න.",
        noVoice = "This phone has no Sinhala voice installed. The text is on the screen.",
        languageHint = "භාෂාව වෙනස් කිරීමට, හඬ අඩු කරන බොත්තම ඔබාගෙන සිටින්න.",
        steps = listOf(
            "Kan වෙත සාදරයෙන් පිළිගනිමු. Kan ලියවිලි හඬ නගා කියවයි. අපි පුහුණු වෙමු. ලේබලයක් පිටුපස කැමරාවෙන් අත්ලක පමණ දුරින් තබා, හඬ වැඩි කරන බොත්තම ඔබන්න.",
            "හොඳයි. නැවත ඇසීමට හඬ අඩු කරන බොත්තම ඔබන්න.",
            "ඔබ සූදානම්. Kan හට විශ්වාස නැති විට එය පවසයි. එවිට ටිකක් ළං වී නැවත උත්සාහ කරන්න. මෙම පියවර නැවත ඇසීමට, කියවන්න බොත්තම ඔබාගෙන සිටින්න.",
        ),
    ),
    TAMIL(
        tess = "tam",
        locale = Locale("ta", "IN"),
        nameInOwnScript = "தமிழ்",
        ready = "தயார். படிக்க ஒலி கூட்டும் பொத்தானை அழுத்தவும்.",
        reading = "படிக்கிறது.",
        notSure = "உறுதியாக இல்லை. சற்று அருகில் வந்து மீண்டும் முயற்சிக்கவும்.",
        partlyRead = "சில வரிகள் தெளிவாக இல்லை. சற்று அருகில் வந்து மீண்டும் முயற்சிக்கவும்.",
        nothingFound = "எழுத்து எதுவும் கிடைக்கவில்லை. மீண்டும் முயற்சிக்கவும்.",
        noVoice = "This phone has no Tamil voice installed. The text is on the screen.",
        languageHint = "மொழியை மாற்ற, ஒலி குறைக்கும் பொத்தானை அழுத்திப் பிடிக்கவும்.",
        steps = listOf(
            "Kan உங்களை வரவேற்கிறது. Kan எழுத்துக்களை உரக்கப் படிக்கும். பயிற்சி செய்வோம். ஒரு லேபிளை பின் கேமராவிலிருந்து ஒரு கை அகல தூரத்தில் பிடித்து, ஒலி கூட்டும் பொத்தானை அழுத்தவும்.",
            "நன்று. மீண்டும் கேட்க ஒலி குறைக்கும் பொத்தானை அழுத்தவும்.",
            "நீங்கள் தயார். Kan உறுதியாக இல்லையென்றால் அதைச் சொல்லும். அப்போது சற்று அருகில் வந்து மீண்டும் முயற்சிக்கவும். இந்தப் படிகளை மீண்டும் கேட்க, படி பொத்தானை அழுத்திப் பிடிக்கவும்.",
        ),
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
