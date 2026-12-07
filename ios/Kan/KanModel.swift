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
            if UserDefaults.standard.bool(forKey: "kan.introDone") { self.say(self.lang.ready) }
            else { self.firstRun() }
        }
    }

    // MARK: - Onboarding

    private var firstSession = false

    /// First launch: say how to change language in all three languages, then the walkthrough.
    private func firstRun() {
        firstSession = true
        UserDefaults.standard.set(true, forKey: "kan.introDone")
        speaker.stop()
        for l in Lang.allCases { speaker.say(l.languageHint, l, interrupt: false) }
        showIntro(interrupt: false)
    }

    /// The spoken walkthrough. Long press on Read plays it again.
    func playIntro() { showIntro(interrupt: true) }

    private func showIntro(interrupt: Bool) {
        lastText = lang.intro
        status = lang.nameInOwnScript
        result = lang.intro
        if !speaker.say(lang.intro, lang, interrupt: interrupt), !lang.noVoice.isEmpty { speaker.sayEnglish(lang.noVoice) }
    }

    func say(_ text: String) {
        if !speaker.say(text, lang) {
            if !lang.noVoice.isEmpty { speaker.sayEnglish(lang.noVoice) }
        }
    }

    // MARK: - Buttons

    func read() {
        guard !busy else { return }
        firstSession = false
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
        else if r.safe { outcome = "read" }
        else if r.confidence < Reader.minConfidence { outcome = "not_sure" }
        else { outcome = "not_sure_disagree" }
        log.write("read", lang, aimMs: aimMs, captureMs: captureMs, ocrMs: r.ms, totalMs: totalMs, chars: r.text.count,
                  confidence: r.confidence, outcome: outcome, confidence2: r.confidence2, agree: r.agree)
        info = "Aim \(aimMs) ms · photo \(captureMs) ms · read \(r.ms) ms · confidence \(r.confidence)% / \(r.confidence2)%" + (r.agree ? " · reads match" : "")
        // Felt as well as heard: a double tap when Kan reads, a buzz when it holds back.
        let feel = UINotificationFeedbackGenerator()
        feel.notificationOccurred(outcome == "read" ? .success : outcome == "nothing" ? .error : .warning)
        switch outcome {
        case "nothing":
            lastText = lang.nothingFound; status = lang.nothingFound; result = ""; say(lang.nothingFound)
        case "read":
            lastText = r.text; status = lang.nameInOwnScript; result = r.text; say(r.text)
        default:
            // Safety rule: never read out a guess, and never show it either: a low-vision user could
            // try to read it from the screen. The guess stays in the test log only.
            lastText = lang.notSure; status = lang.notSure; result = ""; say(lang.notSure)
        }
    }

    func repeatLast() {
        if let t = lastText { say(t) } else { say(lang.ready) }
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
        if firstSession { result = lang.intro; lastText = lang.intro; speaker.say(lang.intro, lang, interrupt: false) }
    }
}
