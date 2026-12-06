import AVFoundation

/// Aiming by sound: beeps get faster as the picture gets sharper; when it has been sharp and steady
/// for a moment, Kan takes the photo itself. Same rule as the Android app.
final class Aimer {
    private let camera: Camera
    private let beeper = Beeper()
    private var timer: Timer?

    init(camera: Camera) { self.camera = camera }

    /// Beep while aiming, then call `onReady` with how long aiming took (ms).
    /// Gives up waiting after `maxMs` and takes the photo anyway.
    func guide(maxMs: Double = 3000, onReady: @escaping (Int) -> Void) {
        cancel()
        let start = Date()
        var best = 0.0
        var nextBeep = Date()
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] t in
            guard let self else { t.invalidate(); return }
            let elapsed = Date().timeIntervalSince(start) * 1000
            let s = self.camera.sharpness
            best = max(best, s)
            let ratio = best > 0 ? min(1, s / best) : 0
            if Date() >= nextBeep {
                self.beeper.beep()
                nextBeep = Date().addingTimeInterval((600 - 480 * ratio) / 1000)
            }
            let h = self.camera.history
            let steady = h.count >= 4 && {
                let last = Array(h.suffix(4)); let lo = last.min()!, hi = last.max()!
                return hi > 0 && (hi - lo) / hi < 0.15
            }()
            if (steady && s >= 0.8 * best && elapsed > 700) || elapsed > maxMs {
                t.invalidate(); self.timer = nil
                onReady(Int(elapsed))
            }
        }
    }

    func cancel() { timer?.invalidate(); timer = nil }
}

/// A short soft beep, generated once and replayed.
final class Beeper {
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private var buffer: AVAudioPCMBuffer?

    init() {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        let n = AVAudioFrameCount(44100 * 0.06)
        if let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n) {
            b.frameLength = n
            let ch = b.floatChannelData![0]
            for i in 0..<Int(n) {
                let env = sin(Double.pi * Double(i) / Double(n))            // fade in and out
                ch[i] = Float(sin(2 * Double.pi * 1000 * Double(i) / 44100) * env * 0.35)
            }
            buffer = b
        }
        try? engine.start()
    }

    func beep() {
        guard let b = buffer else { return }
        if !engine.isRunning { try? engine.start() }
        node.scheduleBuffer(b, at: nil, options: .interrupts)
        if !node.isPlaying { node.play() }
    }
}
