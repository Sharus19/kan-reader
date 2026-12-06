import Foundation

/// The three languages Kan reads and speaks. Phrases match the Android app (app/src/main/java/ca/afflu/kan/Lang.kt).
enum Lang: String, CaseIterable, Codable {
    case english, sinhala, tamil

    /// Tesseract model name in the tessdata folder.
    var tess: String {
        switch self { case .english: "eng"; case .sinhala: "sin"; case .tamil: "tam" }
    }

    /// Voice language for AVSpeechSynthesizer.
    var voice: String {
        switch self { case .english: "en-GB"; case .sinhala: "si-LK"; case .tamil: "ta-IN" }
    }

    var nameInOwnScript: String {
        switch self { case .english: "English"; case .sinhala: "සිංහල"; case .tamil: "தமிழ்" }
    }

    var ready: String {
        switch self {
        case .english: "Ready. Press volume up to read."
        case .sinhala: "සූදානම්. කියවීමට හඬ වැඩි කරන බොත්තම ඔබන්න."
        case .tamil: "தயார். படிக்க ஒலி கூட்டும் பொத்தானை அழுத்தவும்."
        }
    }

    /// Spoken on first launch in all three languages, so anyone can find their own language.
    var languageHint: String {
        switch self {
        case .english: "To change language, hold volume down."
        case .sinhala: "භාෂාව වෙනස් කිරීමට, හඬ අඩු කරන බොත්තම ඔබාගෙන සිටින්න."
        case .tamil: "மொழியை மாற்ற, ஒலி குறைக்கும் பொத்தானை அழுத்திப் பிடிக்கவும்."
        }
    }

    /// The spoken walkthrough: first launch, and again on a long press of Read (native-speaker check pending).
    var intro: String {
        switch self {
        case .english: "Welcome to Kan. Kan reads printed writing aloud. It works without the internet, and your photos never leave the phone. Hold the phone flat, about a hand's width above the label, with the back camera facing it. Press volume up to read. Kan beeps to help you aim, then reads. Press volume down to hear the last reading again. Hold volume down to change language. If Kan is not sure, it says so instead of guessing. Then move a little closer and try again. To hear these instructions again, press and hold the Read button."
        case .sinhala: "Kan වෙත සාදරයෙන් පිළිගනිමු. Kan මුද්‍රිත අකුරු හඬ නගා කියවයි. එයට අන්තර්ජාලය අවශ්‍ය නැත, ඔබේ ඡායාරූප දුරකථනයෙන් පිටතට යන්නේ නැත. දුරකථනය සමතලාව, ලේබලයට අත්ලක පමණ ඉහළින්, පිටුපස කැමරාව ලේබලය දෙසට හරවා අල්ලාගන්න. කියවීමට හඬ වැඩි කරන බොත්තම ඔබන්න. ඉලක්ක කිරීමට Kan බීප් හඬ නගයි, පසුව කියවයි. අවසන් කියවීම නැවත ඇසීමට හඬ අඩු කරන බොත්තම ඔබන්න. භාෂාව වෙනස් කිරීමට හඬ අඩු කරන බොත්තම ඔබාගෙන සිටින්න. Kan හට විශ්වාස නැති විට, අනුමාන නොකර එය පවසයි. එවිට ටිකක් ළං වී නැවත උත්සාහ කරන්න. මෙම උපදෙස් නැවත ඇසීමට, කියවන්න බොත්තම ඔබාගෙන සිටින්න."
        case .tamil: "Kan உங்களை வரவேற்கிறது. Kan அச்சிடப்பட்ட எழுத்துக்களை உரக்கப் படிக்கும். இதற்கு இணையம் தேவையில்லை, உங்கள் படங்கள் தொலைபேசியை விட்டு வெளியே செல்லாது. தொலைபேசியை சமமாக, லேபிளுக்கு மேலே ஒரு கை அகல உயரத்தில், பின் கேமரா லேபிளை நோக்கியபடி பிடிக்கவும். படிக்க ஒலி கூட்டும் பொத்தானை அழுத்தவும். குறிவைக்க உதவ Kan பீப் ஒலி எழுப்பும், பிறகு படிக்கும். கடைசியாகப் படித்ததை மீண்டும் கேட்க ஒலி குறைக்கும் பொத்தானை அழுத்தவும். மொழியை மாற்ற ஒலி குறைக்கும் பொத்தானை அழுத்திப் பிடிக்கவும். Kan உறுதியாக இல்லையென்றால், ஊகிக்காமல் அதைச் சொல்லும். அப்போது சற்று அருகில் வந்து மீண்டும் முயற்சிக்கவும். இந்த வழிமுறைகளை மீண்டும் கேட்க, படி பொத்தானை அழுத்திப் பிடிக்கவும்."
        }
    }

    /// Label for the on-screen Repeat button (native-speaker check pending).
    var repeatLabel: String {
        switch self { case .english: "Repeat"; case .sinhala: "නැවත"; case .tamil: "மீண்டும்" }
    }

    var reading: String {
        switch self { case .english: "Reading."; case .sinhala: "කියවමින්."; case .tamil: "படிக்கிறது." }
    }

    var notSure: String {
        switch self {
        case .english: "Not sure. Move a little closer and try again."
        case .sinhala: "විශ්වාස නැත. ටිකක් ළං වී නැවත උත්සාහ කරන්න."
        case .tamil: "உறுதியாக இல்லை. சற்று அருகில் வந்து மீண்டும் முயற்சிக்கவும்."
        }
    }

    var nothingFound: String {
        switch self {
        case .english: "No writing found. Try again."
        case .sinhala: "ලියවිල්ලක් හමු නොවීය. නැවත උත්සාහ කරන්න."
        case .tamil: "எழுத்து எதுவும் கிடைக்கவில்லை. மீண்டும் முயற்சிக்கவும்."
        }
    }

    /// Said in English when this language has no voice on the phone.
    var noVoice: String {
        switch self {
        case .english: ""
        case .sinhala: "This phone has no Sinhala voice installed. The text is on the screen."
        case .tamil: "This phone has no Tamil voice installed. The text is on the screen."
        }
    }

    var next: Lang {
        let all = Lang.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }

    static var saved: Lang {
        get { Lang(rawValue: UserDefaults.standard.string(forKey: "lang") ?? "") ?? .english }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "lang") }
    }
}
