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
        var downStart: Date?
        init(_ p: CameraView) { parent = p }
    }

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
            case .began: c.downStart = Date()
            case .ended:
                let held = c.downStart.map { Date().timeIntervalSince($0) } ?? 0
                c.downStart = nil
                if held >= 0.9 { c.parent.onHoldRepeat() } else { c.parent.onRepeat() }
            case .cancelled: c.downStart = nil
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
