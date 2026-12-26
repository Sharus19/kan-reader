import Foundation
import UIKit
import libtesseract
import Vision

/// Offline text reading with Tesseract (fast models for Sinhala, Tamil and English), the same engine,
/// models and safety rule as the Android app.
final class Reader {

    struct Result { let text: String; let confidence: Int; let ms: Int }

    /// A checked reading: two looks at the same photo. `safe` means Kan may say it aloud.
    struct Checked {
        let text: String
        let confidence: Int
        let confidence2: Int
        let agree: Bool
        let ms: Int
        /// Some lines were left out because the two reads differed. Kan must say so.
        var partial: Bool = false
        var safe: Bool { !text.isEmpty && agree && confidence >= Reader.minConfidence }
    }

    /// Below this confidence on the first read, Kan says "not sure" instead of reading.
    static let minConfidence = 80

    private var engines: [Lang: OpaquePointer] = [:]
    private let lock = NSLock()
    private let dataPath: String

    init(bundle: Bundle = .main) {
        // The tessdata folder is copied into the app as a folder resource.
        dataPath = (bundle.resourcePath ?? "") + "/tessdata"
    }

    deinit {
        for api in engines.values { TessBaseAPIEnd(api); TessBaseAPIDelete(api) }
    }

    private func engine(_ lang: Lang) -> OpaquePointer? {
        if let e = engines[lang] { return e }
        guard let api = TessBaseAPICreate() else { return nil }
        // Tesseract accepts either the tessdata folder or its parent, depending on the build. Try both.
        var ok = TessBaseAPIInit2(api, dataPath, lang.tess, OEM_LSTM_ONLY) == 0
        if !ok { ok = TessBaseAPIInit2(api, (dataPath as NSString).deletingLastPathComponent, lang.tess, OEM_LSTM_ONLY) == 0 }
        guard ok else { TessBaseAPIDelete(api); return nil }
        TessBaseAPISetPageSegMode(api, PSM_AUTO)
        engines[lang] = api
        return api
    }

    /// Warm up a model so the first real read is not slow.
    func preload(_ lang: Lang) { lock.lock(); _ = engine(lang); lock.unlock() }

    func read(_ image: CGImage, lang: Lang) -> Result {
        if lang == .english { return vision(image) }
        lock.lock(); defer { lock.unlock() }
        let start = Date()
        // Black and white, not colour: Tesseract's own colour handling loses light text on strong colours
        // (white on Nivea blue read as nothing in colour, and perfectly in grey).
        guard let api = engine(lang), let grey = Reader.grey(image) else { return Result(text: "", confidence: 0, ms: 0) }
        grey.data.withUnsafeBytes { raw in
            TessBaseAPISetImage(api, raw.bindMemory(to: UInt8.self).baseAddress, Int32(grey.width), Int32(grey.height), 1, Int32(grey.width))
        }
        var text = ""
        if let c = TessBaseAPIGetUTF8Text(api) { text = String(cString: c); TessDeleteText(c) }
        let conf = Int(TessBaseAPIMeanTextConf(api))
        TessBaseAPIClear(api)
        return Result(text: Reader.clean(text), confidence: conf, ms: Int(Date().timeIntervalSince(start) * 1000))
    }

    /// English uses Apple's own on-device reader (Vision): offline, free, and much better than
    /// Tesseract on photos of bottles and boxes. It has no Sinhala or Tamil, so those stay on Tesseract.
    /// Confidence is the mean of Vision's per-line confidence, 0 to 100.
    private func vision(_ image: CGImage) -> Result {
        let start = Date()
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        request.usesLanguageCorrection = true
        do { try VNImageRequestHandler(cgImage: image, options: [:]).perform([request]) }
        catch { return Result(text: "", confidence: 0, ms: 0) }
        // Top to bottom (Vision's y axis points up).
        let lines = (request.results ?? [])
            .sorted { $0.boundingBox.minY > $1.boundingBox.minY }
            .compactMap { $0.topCandidates(1).first }
        var sum: Double = 0
        for line in lines { sum += Double(line.confidence) }
        let conf: Int = lines.isEmpty ? 0 : Int(sum / Double(lines.count) * 100)
        let text = lines.map(\.string).joined(separator: "\n")
        return Result(text: Reader.clean(text), confidence: conf, ms: Int(Date().timeIntervalSince(start) * 1000))
    }

    /// Read twice: the photo as taken, then the same photo at another size. Tesseract's mistakes change
    /// with size, so two matching reads with high confidence are much less likely to be wrong.
    func readChecked(_ image: CGImage, lang: Lang) -> Checked {
        let first = read(image, lang: lang)
        if first.text.isEmpty || first.confidence < Reader.minConfidence {
            return Checked(text: first.text, confidence: first.confidence, confidence2: 0, agree: false, ms: first.ms)
        }
        guard let other = Reader.otherSize(image) else {
            return Checked(text: first.text, confidence: first.confidence, confidence2: 0, agree: false, ms: first.ms)
        }
        let second = read(other, lang: lang)
        // Keep only the lines both reads saw the same way. One stray mark no longer throws the whole
        // label away, and every line we speak was still read identically twice.
        let kept = Reader.agreedLines(first.text, second.text)
        // When nothing agrees, keep the first read (for the log) and mark it unsafe: Kan says "not sure".
        return Checked(text: kept.isEmpty ? first.text : kept, confidence: first.confidence, confidence2: second.confidence,
                       agree: !kept.isEmpty, ms: first.ms + second.ms,
                       partial: !kept.isEmpty && Reader.leftOut(kept, first.text, second.text))
    }

    /// Lines of `a` that also appear in `b` (after tidying spaces), in order. Returns "" unless the kept
    /// lines hold at least 40% of the letters and digits in `a`, so a few lucky fragments of a blurry
    /// photo are never spoken.
    static func agreedLines(_ a: String, _ b: String) -> String {
        func norm(_ s: String) -> String {
            s.replacingOccurrences(of: "\u{200D}", with: "").split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        }
        func count(_ s: String) -> Int { s.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.count }
        let other = Set(b.components(separatedBy: .newlines).map(norm))
        let lines = a.components(separatedBy: .newlines).map(norm).filter { !$0.isEmpty }
        let kept = lines.filter { other.contains($0) && count($0) >= 3 }
        let total = count(lines.joined()), keptCount = count(kept.joined())
        guard keptCount >= 4, total > 0, Double(keptCount) / Double(total) >= 0.4 else { return "" }
        return kept.joined(separator: "\n")
    }

    /// True when either read saw a line that is not in `kept`. A dropped line can be the dose on a medicine
    /// box, so Kan says that some of the text was not clear instead of skipping it silently.
    static func leftOut(_ kept: String, _ a: String, _ b: String) -> Bool {
        func norm(_ s: String) -> String {
            s.replacingOccurrences(of: "\u{200D}", with: "").split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        }
        let spoken = Set(kept.components(separatedBy: .newlines).map(norm))
        let seen = a.components(separatedBy: .newlines) + b.components(separatedBy: .newlines)
        return seen.map(norm).contains { !$0.isEmpty && !spoken.contains($0) }
    }

    // MARK: - Text tidy-up (same rules as Android Reader.clean)

    static func clean(_ raw: String) -> String {
        let fixed = raw.replacingOccurrences(of: "\u{200C}", with: "")
            .replacingOccurrences(of: "\u{0D94}\u{0DDF}", with: "\u{0D96}")
        let edge = CharacterSet(charactersIn: ".,_|'\"`~-")
        return fixed.components(separatedBy: .newlines)
            .map { line in
                line.split(whereSeparator: { $0.isWhitespace })
                    .filter { tok in tok.unicodeScalars.contains { CharacterSet.alphanumerics.contains($0) } }
                    .map { tok -> String in
                        let t = String(tok).trimmingCharacters(in: edge)
                        return t.isEmpty ? String(tok) : t
                    }
                    .joined(separator: " ")
            }
            .filter { line in line.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.count >= 2 }
            .joined(separator: "\n")
    }

    static func same(_ a: String, _ b: String) -> Bool {
        func norm(_ s: String) -> String {
            s.replacingOccurrences(of: "\u{200D}", with: "").split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        }
        return norm(a) == norm(b)
    }

    // MARK: - Images

    /// Rotate upright and shrink very large photos, which slow Tesseract without helping it.
    static func prepare(_ image: UIImage, maxSide: CGFloat = 2000) -> CGImage? {
        let size = image.size
        let scale = min(1, maxSide / max(size.width, size.height))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))   // draw() applies the photo's orientation
        }.cgImage
    }

    /// Small crops get bigger, big photos get smaller, so the second read sees a different picture.
    static func otherSize(_ image: CGImage) -> CGImage? {
        let f: CGFloat = max(image.width, image.height) <= 1400 ? 1.5 : 0.67
        let w = Int(CGFloat(image.width) * f), h = Int(CGFloat(image.height) * f)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage()
    }

    private static func grey(_ image: CGImage) -> (data: Data, width: Int, height: Int)? {
        let w = image.width, h = image.height
        var data = Data(count: w * h)
        let ok = data.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return ok ? (data, w, h) : nil
    }
}
