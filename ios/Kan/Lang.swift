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

    /// First-launch practice, one step at a time. Each step waits for the user to do it
    /// (1: press volume up, 2: press volume down, 3: done). Native-speaker check pending.
    func step(_ n: Int) -> String {
        switch (self, n) {
        case (.english, 1): "Welcome to Kan. Kan reads writing aloud. Let's practise. Hold a label a hand's width from the back camera, then press volume up."
        case (.english, 2): "Well done. Press volume down to hear it again."
        case (.english, 3): "You're ready. If Kan is not sure, it says so. Then move a little closer and try again. To hear these steps again, hold the Read button."
        case (.sinhala, 1): "Kan වෙත සාදරයෙන් පිළිගනිමු. Kan ලියවිලි හඬ නගා කියවයි. අපි පුහුණු වෙමු. ලේබලයක් පිටුපස කැමරාවෙන් අත්ලක පමණ දුරින් තබා, හඬ වැඩි කරන බොත්තම ඔබන්න."
        case (.sinhala, 2): "හොඳයි. නැවත ඇසීමට හඬ අඩු කරන බොත්තම ඔබන්න."
        case (.sinhala, 3): "ඔබ සූදානම්. Kan හට විශ්වාස නැති විට එය පවසයි. එවිට ටිකක් ළං වී නැවත උත්සාහ කරන්න. මෙම පියවර නැවත ඇසීමට, කියවන්න බොත්තම ඔබාගෙන සිටින්න."
        case (.tamil, 1): "Kan உங்களை வரவேற்கிறது. Kan எழுத்துக்களை உரக்கப் படிக்கும். பயிற்சி செய்வோம். ஒரு லேபிளை பின் கேமராவிலிருந்து ஒரு கை அகல தூரத்தில் பிடித்து, ஒலி கூட்டும் பொத்தானை அழுத்தவும்."
        case (.tamil, 2): "நன்று. மீண்டும் கேட்க ஒலி குறைக்கும் பொத்தானை அழுத்தவும்."
        case (.tamil, 3): "நீங்கள் தயார். Kan உறுதியாக இல்லையென்றால் அதைச் சொல்லும். அப்போது சற்று அருகில் வந்து மீண்டும் முயற்சிக்கவும். இந்தப் படிகளை மீண்டும் கேட்க, படி பொத்தானை அழுத்திப் பிடிக்கவும்."
        default: ""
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

    /// After a reading that left out unclear lines (native-speaker check pending).
    var partlyRead: String {
        switch self {
        case .english: "Some of the text was not clear. Move a little closer and try again."
        case .sinhala: "සමහර පේළි පැහැදිලි නැත. ටිකක් ළං වී නැවත උත්සාහ කරන්න."
        case .tamil: "சில வரிகள் தெளிவாக இல்லை. சற்று அருகில் வந்து மீண்டும் முயற்சிக்கவும்."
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
