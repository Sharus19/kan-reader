import SwiftUI
import AVFoundation
import AVKit

/// Camera preview that also takes over the hardware buttons while Kan is open
/// (AVCaptureEventInteraction, iOS 17.2+): volume up reads, volume down repeats,
/// holding volume down switches language. The Action button and Camera Control act like volume down.
struct CameraView: UIViewRepresentable {
    let session: AVCaptureSession
    var onRead: () -> Void
    var onRepeat: () -> Void
    var onHoldRepeat: () -> Void

    final class Preview: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    final class Coordinator {
        var parent: CameraView
        var holdTimer: Timer?
        var switched = false
        init(_ p: CameraView) { parent = p }

        /// Switch language while the button is still held, with a tap felt in the hand, so people
        /// know when to let go. Repeated "began" events (key repeat) do not restart the hold.
        func down() {
            guard holdTimer == nil, !switched else { return }
            holdTimer = Timer.scheduledTimer(withTimeInterval: CameraView.holdSeconds, repeats: false) { [weak self] _ in
                guard let self else { return }
                self.holdTimer = nil
                self.switched = true
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                self.parent.onHoldRepeat()
            }
        }

        func up(cancelled: Bool) {
            holdTimer?.invalidate(); holdTimer = nil
            if !switched && !cancelled { parent.onRepeat() }
            switched = false
        }
    }

    /// How long to hold volume down to switch language. Same as Android.
    static let holdSeconds = 0.7

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> Preview {
        let v = Preview()
        v.preview.session = session
        v.preview.videoGravity = .resizeAspectFill
        v.isAccessibilityElement = false
        let c = context.coordinator
        // Primary: volume down, Action button, Camera Control. Secondary: volume up.
        let interaction = AVCaptureEventInteraction(primary: { event in
            switch event.phase {
            case .began: c.down()
            case .ended: c.up(cancelled: false)
            case .cancelled: c.up(cancelled: true)
            @unknown default: break
            }
        }, secondary: { event in
            if event.phase == .ended { c.parent.onRead() }
        })
        v.addInteraction(interaction)
        return v
    }

    func updateUIView(_ uiView: Preview, context: Context) { context.coordinator.parent = self }
}
