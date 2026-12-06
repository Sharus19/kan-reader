import AVFoundation
import UIKit

/// Camera with a live sharpness reading for aiming by sound, and still photos for reading.
final class Camera: NSObject, ObservableObject {
    let session = AVCaptureSession()
    private let photoOut = AVCapturePhotoOutput()
    private let videoOut = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "kan.camera")
    private var photoDone: ((UIImage?) -> Void)?

    /// Latest sharpness (mean absolute Laplacian of the brightness plane), updated about 15 times a second.
    private(set) var sharpness: Double = 0
    private var recent: [Double] = []
    private let recentLock = NSLock()

    @Published var authorized = false

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: configure()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { ok in if ok { self.configure() } }
        default: DispatchQueue.main.async { self.authorized = false }
        }
    }

    private func configure() {
        queue.async {
            guard self.session.inputs.isEmpty else { self.session.startRunning(); return }
            self.session.beginConfiguration()
            self.session.sessionPreset = .photo
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                  let input = try? AVCaptureDeviceInput(device: device),
                  self.session.canAddInput(input) else { self.session.commitConfiguration(); return }
            self.session.addInput(input)
            if self.session.canAddOutput(self.photoOut) { self.session.addOutput(self.photoOut) }
            self.videoOut.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
            self.videoOut.alwaysDiscardsLateVideoFrames = true
            self.videoOut.setSampleBufferDelegate(self, queue: DispatchQueue(label: "kan.sharpness"))
            if self.session.canAddOutput(self.videoOut) { self.session.addOutput(self.videoOut) }
            if (try? device.lockForConfiguration()) != nil {
                if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
                device.unlockForConfiguration()
            }
            self.session.commitConfiguration()
            self.session.startRunning()
            DispatchQueue.main.async { self.authorized = true }
        }
    }

    func stop() { queue.async { self.session.stopRunning() } }

    func takePhoto(_ done: @escaping (UIImage?) -> Void) {
        queue.async {
            self.photoDone = done
            self.photoOut.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
        }
    }

    /// The last few sharpness values, newest last.
    var history: [Double] { recentLock.lock(); defer { recentLock.unlock() }; return recent }

    private var lastMeasure = Date.distantPast
}

extension Camera: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let img = photo.fileDataRepresentation().flatMap { UIImage(data: $0) }
        let done = photoDone; photoDone = nil
        DispatchQueue.main.async { done?(img) }
    }
}

extension Camera: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard Date().timeIntervalSince(lastMeasure) > 0.066, let px = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastMeasure = Date()
        CVPixelBufferLockBaseAddress(px, .readOnly); defer { CVPixelBufferUnlockBaseAddress(px, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddressOfPlane(px, 0) else { return }
        let w = CVPixelBufferGetWidthOfPlane(px, 0), h = CVPixelBufferGetHeightOfPlane(px, 0)
        let stride = CVPixelBufferGetBytesPerRowOfPlane(px, 0)
        let p = base.assumingMemoryBound(to: UInt8.self)
        let step = 4
        var sum = 0.0, n = 0
        var y = step
        while y < h - step {
            var x = step
            while x < w - step {
                let c = Int(p[y * stride + x]), l = Int(p[y * stride + x - step]), r = Int(p[y * stride + x + step])
                let u = Int(p[(y - step) * stride + x]), d = Int(p[(y + step) * stride + x])
                sum += Double(abs(4 * c - l - r - u - d)); n += 1
                x += step * 2
            }
            y += step * 2
        }
        let s = n == 0 ? 0 : sum / Double(n)
        sharpness = s
        recentLock.lock(); recent.append(s); if recent.count > 5 { recent.removeFirst() }; recentLock.unlock()
    }
}
