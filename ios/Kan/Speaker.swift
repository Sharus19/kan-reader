import AVFoundation

/// Speech through the phone's own voices. Later versions will bundle open Sinhala and Tamil voices,
/// as on Android, so every phone speaks all three.
final class Speaker: NSObject {
    private let synth = AVSpeechSynthesizer()

    override init() {
        super.init()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func voice(for lang: Lang) -> AVSpeechSynthesisVoice? {
        if let v = AVSpeechSynthesisVoice(language: lang.voice) { return v }
        let prefix = String(lang.voice.prefix(2))
        return AVSpeechSynthesisVoice.speechVoices().first { $0.language.hasPrefix(prefix) }
    }

    func hasVoice(_ lang: Lang) -> Bool { voice(for: lang) != nil }

    /// Says `text` in `lang`. Returns false when the phone has no voice for that language.
    @discardableResult
    func say(_ text: String, _ lang: Lang, interrupt: Bool = true) -> Bool {
        guard !text.isEmpty, let v = voice(for: lang) else { return false }
        if interrupt { synth.stopSpeaking(at: .immediate) }
        let u = AVSpeechUtterance(string: text)
        u.voice = v
        u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95
        synth.speak(u)
        return true
    }

    func sayEnglish(_ text: String) {
        guard !text.isEmpty else { return }
        synth.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "en-GB")
        synth.speak(u)
    }

    func stop() { synth.stopSpeaking(at: .immediate) }
}
