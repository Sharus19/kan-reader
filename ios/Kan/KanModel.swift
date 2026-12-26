import SwiftUI
import UIKit

/// The reading flow: aim by sound, take the photo, read twice, speak only when sure.
final class KanModel: ObservableObject {
    @Published var lang: Lang = Lang.saved
    @Published var status = ""
    @Published var result = ""
    @Published var info = ""
    @Published var busy = false

    let camera = Camera()
    let speaker = Speaker()
    let log = PhaseLog()
    private lazy var aimer = Aimer(camera: camera)
    private let reader = Reader()
    private var lastText: String?
    private let work = DispatchQueue(label: "kan.read", qos: .userInitiated)

    func start() {
        camera.start()
        status = lang.nameInOwnScript
        work.async { [reader, lang] in reader.preload(lang) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            // The key carries a version: when the practice changes, everyone gets it once more, even
            // people updating from an older build (who never heard the new one).
            if UserDefaults.standard.bool(forKey: KanModel.introKey) { self.say(self.lang.ready) }
            else { self.firstRun() }
        }
    }

    // MARK: - Onboarding

    static let introKey = "kan.introDone.v2"

    /// Practice step waiting for the user: 1 = press volume up, 2 = press volume down, 0 = none.
    private var step = 0

    /// First launch: say how to change language in all three languages, then start the practice.
    private func firstRun() {
        UserDefaults.standard.set(true, forKey: KanModel.introKey)
        speaker.stop()
        for l in Lang.allCases { speaker.say(l.languageHint, l, interrupt: false) }
        startPractice(interrupt: false)
    }

    /// Long press on Read (or the VoiceOver action) starts the practice again.
    func playIntro() { startPractice(interrupt: true) }

    private func startPractice(interrupt: Bool) {
        step = 1
        prompt(interrupt: interrupt)
    }

    /// Say the current step, after anything already being spoken.
    private func prompt(interrupt: Bool = false) {
        let text = lang.step(step == 0 ? 3 : step)
        status = text
        if !speaker.say(text, lang, interrupt: interrupt), !lang.noVoice.isEmpty { speaker.sayEnglish(lang.noVoice) }
    }

    func say(_ text: String) {
        if !speaker.say(text, lang) {
            if !lang.noVoice.isEmpty { speaker.sayEnglish(lang.noVoice) }
        }
    }

    // MARK: - Buttons

    func read() {
        guard !busy else { return }
        busy = true
        speaker.stop()
        status = lang.reading
        let t0 = Date()
        aimer.guide { [weak self] aimMs in
            guard let self else { return }
            self.say(self.lang.reading)
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()   // photo taken
            let shot = Date()
            self.camera.takePhoto { image in
                let captureMs = Int(Date().timeIntervalSince(shot) * 1000)
                guard let image, let cg = Reader.prepare(image) else {
                    self.busy = false
                    self.status = "Photo failed"
                    self.speaker.sayEnglish("The photo failed. Try again.")
                    self.log.write("read", self.lang, aimMs: aimMs, outcome: "photo_error")
                    return
                }
                let lang = self.lang
                self.work.async { [reader = self.reader] in
                    let r = reader.readChecked(cg, lang: lang)
                    let total = Int(Date().timeIntervalSince(t0) * 1000)
                    DispatchQueue.main.async { self.finish(r, aimMs: aimMs, captureMs: captureMs, totalMs: total) }
                }
            }
        }
    }

    private func finish(_ r: Reader.Checked, aimMs: Int, captureMs: Int, totalMs: Int) {
        busy = false
        let outcome: String
        if r.text.isEmpty { outcome = "nothing" }
        else if r.safe { outcome = r.partial ? "read_part" : "read" }
        else if r.confidence < Reader.minConfidence { outcome = "not_sure" }
        else { outcome = "not_sure_disagree" }
        log.write("read", lang, aimMs: aimMs, captureMs: captureMs, ocrMs: r.ms, totalMs: totalMs, chars: r.text.count,
                  confidence: r.confidence, outcome: outcome, confidence2: r.confidence2, agree: r.agree)
        info = "Aim \(aimMs) ms · photo \(captureMs) ms · read \(r.ms) ms · confidence \(r.confidence)% / \(r.confidence2)%" + (r.agree ? " · reads match" : "")
        // Felt as well as heard: a double tap when Kan reads, a buzz when it holds back.
        let feel = UINotificationFeedbackGenerator()
        feel.notificationOccurred(r.safe ? .success : outcome == "nothing" ? .error : .warning)
        switch outcome {
        case "nothing":
            lastText = lang.nothingFound; status = lang.nothingFound; result = ""; say(lang.nothingFound)
        case "read", "read_part":
            let spoken = r.partial ? r.text + "\n" + lang.partlyRead : r.text
            lastText = spoken   // Repeat must include the warning too
            status = r.partial ? lang.partlyRead : lang.nameInOwnScript; result = r.text; say(spoken)
        default:
            // Safety rule: never read out a guess, and never show it either: a low-vision user could
            // try to read it from the screen. The guess stays in the test log only.
            lastText = lang.notSure; status = lang.notSure; result = ""; say(lang.notSure)
        }
        if step == 1 { step = 2; prompt() }
    }

    func repeatLast() {
        if let t = lastText { say(t) } else { say(lang.ready) }
        if step == 2 { step = 0; prompt() }
    }

    func nextLanguage() {
        lang = lang.next
        Lang.saved = lang
        status = lang.nameInOwnScript
        result = ""
        lastText = nil
        work.async { [reader, lang] in reader.preload(lang) }
        say(lang.nameInOwnScript + ". " + lang.ready)
        // While someone is still finding their language on first launch, walk them through in each one they pick.
        if step > 0 { prompt() }   // during practice, say the current step again in the new language
    }
}
