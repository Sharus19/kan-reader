import AVFoundation
#if canImport(SherpaOnnxC)
import SherpaOnnxC
#endif

/// Speech. Uses the phone's own voice when it has one for the language. Sinhala falls back to Dilu,
/// an open Sinhala voice (MIT, chaturadilan/dilu-tts) bundled in the app and run offline with
/// sherpa-onnx, because iPhones have no Sinhala voice.
///
/// Everything goes through one serial queue so lines from both engines come out in order. A new line
/// with interrupt = true clears the queue and stops whatever is playing.
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    private let synth = AVSpeechSynthesizer()
    private let queue = DispatchQueue(label: "kan.speech")
    private let lock = NSLock()
    private var generation = 0
    private var waiting: DispatchSemaphore?

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var dilu: SherpaOnnxOfflineTtsWrapper?

    /// Folder of the bundled Sinhala voice (model.onnx, tokens.txt, espeak-ng-data).
    private let diluDir: URL? = {
        guard let dir = Bundle.main.resourceURL?.appendingPathComponent("Voices/si"),
              FileManager.default.fileExists(atPath: dir.appendingPathComponent("model.onnx").path) else { return nil }
        return dir
    }()

    override init() {
        super.init()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        synth.delegate = self
        engine.attach(player)
        if diluDir != nil { queue.async { _ = self.loadDilu() } }   // warm up off the main thread
    }

    func voice(for lang: Lang) -> AVSpeechSynthesisVoice? {
        if let v = AVSpeechSynthesisVoice(language: lang.voice) { return v }
        let prefix = String(lang.voice.prefix(2))
        return AVSpeechSynthesisVoice.speechVoices().first { $0.language.hasPrefix(prefix) }
    }

    /// True when Kan can speak this language: the phone's own voice, or the bundled Sinhala voice.
    func hasVoice(_ lang: Lang) -> Bool { voice(for: lang) != nil || (lang == .sinhala && diluDir != nil) }

    /// Says `text` in `lang`. Returns false when there is no voice for that language.
    @discardableResult
    func say(_ text: String, _ lang: Lang, interrupt: Bool = true) -> Bool {
        guard !text.isEmpty else { return false }
        if let v = voice(for: lang) {
            enqueue(interrupt) { gen in self.speakSystem(text, v, gen) }
            return true
        }
        if lang == .sinhala, diluDir != nil {
            enqueue(interrupt) { gen in self.speakDilu(text, gen) }
            return true
        }
        return false
    }

    func sayEnglish(_ text: String) {
        guard !text.isEmpty, let v = AVSpeechSynthesisVoice(language: "en-GB") else { return }
        enqueue(true) { gen in self.speakSystem(text, v, gen) }
    }

    func stop() {
        lock.lock(); generation += 1; lock.unlock()
        haltNow()
    }

    // MARK: - Queue

    private var current: Int { lock.lock(); defer { lock.unlock() }; return generation }

    private func enqueue(_ interrupt: Bool, _ job: @escaping (Int) -> Void) {
        lock.lock()
        if interrupt { generation += 1 }
        let gen = generation
        lock.unlock()
        if interrupt { haltNow() }
        queue.async { if gen == self.current { job(gen) } }
    }

    private func haltNow() {
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        player.stop()
        lock.lock(); let w = waiting; waiting = nil; lock.unlock()
        w?.signal()
    }

    private func wait(_ seconds: Double) -> DispatchSemaphore {
        let s = DispatchSemaphore(value: 0)
        lock.lock(); waiting = s; lock.unlock()
        return s
    }

    // MARK: - Phone voice

    private func speakSystem(_ text: String, _ v: AVSpeechSynthesisVoice, _ gen: Int) {
        let done = wait(0)
        let u = AVSpeechUtterance(string: text)
        u.voice = v
        u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95
        DispatchQueue.main.async { self.synth.speak(u) }
        // Wait for this line (a generous cap so a lost callback can never block the queue for long).
        _ = done.wait(timeout: .now() + 5 + Double(text.count) / 8)
    }

    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { release() }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) { release() }

    private func release() {
        lock.lock(); let w = waiting; waiting = nil; lock.unlock()
        w?.signal()
    }

    // MARK: - Dilu (bundled Sinhala)

    private func loadDilu() -> SherpaOnnxOfflineTtsWrapper? {
        if let d = dilu { return d }
        guard let dir = diluDir else { return nil }
        let vits = sherpaOnnxOfflineTtsVitsModelConfig(
            model: dir.appendingPathComponent("model.onnx").path,
            tokens: dir.appendingPathComponent("tokens.txt").path,
            dataDir: dir.appendingPathComponent("espeak-ng-data").path)
        let model = sherpaOnnxOfflineTtsModelConfig(vits: vits, numThreads: 2, debug: 0, provider: "cpu")
        var config = sherpaOnnxOfflineTtsConfig(model: model)
        let d = SherpaOnnxOfflineTtsWrapper(config: &config)
        dilu = d
        return d
    }

    /// For the test: synthesize Sinhala with Dilu and return seconds of audio (0 when it fails).
    func synthesizeSinhalaForTest(_ text: String) -> Double {
        var seconds = 0.0
        queue.sync {
            guard let d = loadDilu() else { return }
            let audio = d.generate(text: text, sid: 0, speed: 0.95)
            if audio.sampleRate > 0 { seconds = Double(audio.samples.count) / Double(audio.sampleRate) }
        }
        return seconds
    }

    private func speakDilu(_ text: String, _ gen: Int) {
        guard let d = loadDilu() else { return }
        // Sentence by sentence, so the first words start quickly on slow phones.
        let parts = text.components(separatedBy: CharacterSet(charactersIn: ".!?\n"))
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        for part in parts {
            guard gen == current else { return }
            let audio = d.generate(text: part, sid: 0, speed: 0.95)
            guard gen == current, !audio.samples.isEmpty else { return }
            play(audio.samples, Double(audio.sampleRate), gen)
        }
    }

    private func play(_ samples: [Float], _ rate: Double, _ gen: Int) {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1),
              let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return }
        buf.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { src in
            buf.floatChannelData![0].update(from: src.baseAddress!, count: samples.count)
        }
        engine.disconnectNodeOutput(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        if !engine.isRunning { try? engine.start() }
        let done = wait(0)
        player.scheduleBuffer(buf, completionCallbackType: .dataPlayedBack) { _ in self.release() }
        player.play()
        _ = done.wait(timeout: .now() + Double(samples.count) / rate + 2)
    }
}
