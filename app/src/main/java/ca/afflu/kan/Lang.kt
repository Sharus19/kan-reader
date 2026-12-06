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
    val languageHint: String,  // first launch: said in all three languages
    val intro: String,         // spoken walkthrough: first launch, and long press on Read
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
        languageHint = "To change language, hold volume down.",
        intro = "Welcome to Kan. Kan reads printed writing aloud. It works without the internet, and your photos never leave the phone. Hold the phone flat, about a hand's width above the label, with the back camera facing it. Press volume up to read. Kan beeps to help you aim, then reads. Press volume down to hear the last reading again. Hold volume down to change language. If Kan is not sure, it says so instead of guessing. Then move a little closer and try again. To hear these instructions again, press and hold the Read button.",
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
        languageHint = "භාෂාව වෙනස් කිරීමට, හඬ අඩු කරන බොත්තම ඔබාගෙන සිටින්න.",
        intro = "Kan වෙත සාදරයෙන් පිළිගනිමු. Kan මුද්‍රිත අකුරු හඬ නගා කියවයි. එයට අන්තර්ජාලය අවශ්‍ය නැත, ඔබේ ඡායාරූප දුරකථනයෙන් පිටතට යන්නේ නැත. දුරකථනය සමතලාව, ලේබලයට අත්ලක පමණ ඉහළින්, පිටුපස කැමරාව ලේබලය දෙසට හරවා අල්ලාගන්න. කියවීමට හඬ වැඩි කරන බොත්තම ඔබන්න. ඉලක්ක කිරීමට Kan බීප් හඬ නගයි, පසුව කියවයි. අවසන් කියවීම නැවත ඇසීමට හඬ අඩු කරන බොත්තම ඔබන්න. භාෂාව වෙනස් කිරීමට හඬ අඩු කරන බොත්තම ඔබාගෙන සිටින්න. Kan හට විශ්වාස නැති විට, අනුමාන නොකර එය පවසයි. එවිට ටිකක් ළං වී නැවත උත්සාහ කරන්න. මෙම උපදෙස් නැවත ඇසීමට, කියවන්න බොත්තම ඔබාගෙන සිටින්න.",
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
        languageHint = "மொழியை மாற்ற, ஒலி குறைக்கும் பொத்தானை அழுத்திப் பிடிக்கவும்.",
        intro = "Kan உங்களை வரவேற்கிறது. Kan அச்சிடப்பட்ட எழுத்துக்களை உரக்கப் படிக்கும். இதற்கு இணையம் தேவையில்லை, உங்கள் படங்கள் தொலைபேசியை விட்டு வெளியே செல்லாது. தொலைபேசியை சமமாக, லேபிளுக்கு மேலே ஒரு கை அகல உயரத்தில், பின் கேமரா லேபிளை நோக்கியபடி பிடிக்கவும். படிக்க ஒலி கூட்டும் பொத்தானை அழுத்தவும். குறிவைக்க உதவ Kan பீப் ஒலி எழுப்பும், பிறகு படிக்கும். கடைசியாகப் படித்ததை மீண்டும் கேட்க ஒலி குறைக்கும் பொத்தானை அழுத்தவும். மொழியை மாற்ற ஒலி குறைக்கும் பொத்தானை அழுத்திப் பிடிக்கவும். Kan உறுதியாக இல்லையென்றால், ஊகிக்காமல் அதைச் சொல்லும். அப்போது சற்று அருகில் வந்து மீண்டும் முயற்சிக்கவும். இந்த வழிமுறைகளை மீண்டும் கேட்க, படி பொத்தானை அழுத்திப் பிடிக்கவும்.",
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
