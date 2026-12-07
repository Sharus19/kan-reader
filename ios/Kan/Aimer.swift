import AVFoundation
import CoreMotion
import UIKit

/// Aiming by sound: beeps get faster as the picture gets sharper; when it has been sharp and steady
/// for a moment, Kan takes the photo itself. Same rule as the Android app.
final class Aimer {
    private let camera: Camera
    private let beeper = Beeper()
    private let tick = UIImpactFeedbackGenerator(style: .light)
    private let motion = CMMotionManager()
    private var spins: [Double] = []      // recent rotation speeds, rad/s
    private var timer: Timer?

    init(camera: Camera) { self.camera = camera }

    /// The phone is held still: no fast turning in the last ~0.3 s. Sharpness alone can look steady
    /// while the phone sweeps smoothly across a counter, which gave blurred photos.
    private var still: Bool {
        guard motion.isGyroAvailable else { return true }
        return spins.count >= 6 && spins.suffix(6).allSatisfy { $0 < 0.35 }
    }

    /// Beep while aiming, then call `onReady` with how long aiming took (ms).
    /// Gives up waiting after `maxMs` and takes the photo anyway.
    func guide(maxMs: Double = 4000, onReady: @escaping (Int) -> Void) {
        cancel()
        spins = []
        if motion.isGyroAvailable {
            motion.gyroUpdateInterval = 0.05
            motion.startGyroUpdates(to: .main) { [weak self] data, _ in
                guard let self, let r = data?.rotationRate else { return }
                self.spins.append((r.x * r.x + r.y * r.y + r.z * r.z).squareRoot())
                if self.spins.count > 20 { self.spins.removeFirst() }
            }
        }
        tick.prepare()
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
                self.tick.impactOccurred(intensity: 0.4 + 0.6 * ratio)   // felt as well as heard
                nextBeep = Date().addingTimeInterval((600 - 480 * ratio) / 1000)
            }
            let h = self.camera.history
            let steady = h.count >= 4 && {
                let last = Array(h.suffix(4)); let lo = last.min()!, hi = last.max()!
                return hi > 0 && (hi - lo) / hi < 0.15
            }()
            if (steady && self.still && s >= 0.8 * best && elapsed > 700) || elapsed > maxMs {
                t.invalidate(); self.timer = nil
                self.motion.stopGyroUpdates()
                onReady(Int(elapsed))
            }
        }
    }

    func cancel() { timer?.invalidate(); timer = nil; motion.stopGyroUpdates() }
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
