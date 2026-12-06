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
