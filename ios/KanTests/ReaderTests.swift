import XCTest
import UIKit
@testable import Kan

/// Runs Kan's real reading code (two reads, 80% rule) on the iPhone simulator, on the same
/// benchmark pictures as the Android on-device test, plus blank pictures that must stay silent.
/// Prints a Markdown report with the prefix KANBENCH| for the CI summary.
final class ReaderTests: XCTestCase {

    struct Item { let name: String; let lang: Lang; let level: String; let truth: String; let image: CGImage }

    private func norm(_ s: String) -> String {
        s.precomposedStringWithCanonicalMapping.replacingOccurrences(of: "\u{200D}", with: "")
            .replacingOccurrences(of: "\u{200C}", with: "").split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    private func items() throws -> [Item] {
        let dir = (Bundle(for: ReaderTests.self).resourcePath ?? "") + "/testset"
        let data = try Data(contentsOf: URL(fileURLWithPath: dir + "/truth.json"))
        let rows = try JSONSerialization.jsonObject(with: data) as! [[String: Any]]
        var out: [Item] = []
        for r in rows {
            let file = r["file"] as! String
            guard let img = UIImage(contentsOfFile: dir + "/" + file)?.cgImage else { continue }
            let lang: Lang = ["si": .sinhala, "ta": .tamil][r["lang"] as! String] ?? .english
            out.append(Item(name: file, lang: lang, level: r["level"] as! String, truth: r["text"] as! String, image: img))
        }
        // Blank pictures: plain, light noise, heavy noise
        var rng = SystemRandomNumberGenerator()
        for k in 0..<6 {
            let w = 600, h = 120, noise = [0, 18, 35][k % 3]
            var px = [UInt8](repeating: 235, count: w * h)
            if noise > 0 { for i in px.indices { px[i] = UInt8(clamping: 235 + Int.random(in: -noise...noise, using: &rng)) } }
            let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
            out.append(Item(name: "blank_\(k)", lang: Lang.allCases[k % 3], level: "blank", truth: "", image: ctx.makeImage()!))
        }
        return out
    }

    func testReadAllAndReport() throws {
        let reader = Reader()
        let all = try items()
        XCTAssertGreaterThan(all.count, 90, "benchmark pictures missing")
        var rows: [(Item, Reader.Checked, Bool, Int)] = []
        for it in all {
            let t0 = Date()
            let r = reader.readChecked(it.image, lang: it.lang)
            rows.append((it, r, norm(r.text) == norm(it.truth), Int(Date().timeIntervalSince(t0) * 1000)))
        }
        var md = ["# Kan on the iPhone simulator", "",
                  "Device: \(UIDevice.current.model), iOS \(UIDevice.current.systemVersion)", "",
                  "Voices: " + Lang.allCases.map { "\($0.rawValue): " + (Speaker().hasVoice($0) ? "voice available" : "no voice") }.joined(separator: "; "), "",
                  "Rule: speak only when Tesseract is at least \(Reader.minConfidence)% confident and a second read at another size matches.", "",
                  "| Language | Pictures | Count | Read aloud correctly | Read aloud wrongly | Held back | ms per picture |",
                  "|---|---|---:|---:|---:|---:|---:|"]
        for lang in Lang.allCases {
            for level in ["clean", "mild", "hard", "blank"] {
                let g = rows.filter { $0.0.lang == lang && $0.0.level == level }
                if g.isEmpty { continue }
                let ok = g.filter { $0.1.safe && $0.2 }.count, bad = g.filter { $0.1.safe && !$0.2 }.count
                let held = g.filter { !$0.1.safe }.count, ms = g.map { $0.3 }.reduce(0, +) / g.count
                md.append("| \(lang.rawValue) | \(level) | \(g.count) | \(ok) | \(bad) | \(held) | \(ms) |")
            }
        }
        let wrong = rows.filter { $0.1.safe && !$0.2 }
        md.append("")
        md.append("**Total:** \(rows.filter { $0.1.safe && $0.2 }.count) read correctly, \(wrong.count) read wrongly, \(rows.filter { !$0.1.safe }.count) held back, out of \(rows.count).")
        for w in wrong { md.append("- \(w.0.name): expected `\(w.0.truth)`, said `\(w.1.text)` (\(w.1.confidence)% / \(w.1.confidence2)%)") }
        md.append(contentsOf: realPhotos(reader))
        for line in md { print("KANBENCH|" + line) }

        XCTAssertTrue(rows.filter { $0.0.level == "blank" && $0.1.safe }.isEmpty, "A blank picture was read aloud")
        XCTAssertGreaterThan(rows.filter { $0.1.safe && $0.2 }.count, 40, "Reading looks broken")
    }

    /// A line that only one read saw must never vanish silently: it could be the dose.
    func testLeftOutLinesAreReported() {
        let a = "Paracetamol\n500 mg tablets\nTake 2 every 6 hours"
        let b = "Paracetamol\n500 mg tablets\nTake 7 every 6 hours"
        let kept = Reader.agreedLines(a, b)
        XCTAssertFalse(kept.contains("every"), "The unclear dose was kept")
        XCTAssertTrue(Reader.leftOut(kept, a, b), "The missing dose was not reported")
        XCTAssertTrue(Reader.leftOut("Paracetamol", "Paracetamol", "Paracetamol\n10 mg"), "A line only the second read saw was not reported")
        XCTAssertFalse(Reader.leftOut(Reader.agreedLines(a, a), a, a), "A full reading was called partial")
    }

    func testBundledSinhalaVoiceSpeaks() {
        let start = Date()
        let seconds = Speaker().synthesizeSinhalaForTest("විශ්වාස නැත. ටිකක් ළං වී නැවත උත්සාහ කරන්න.")
        print(String(format: "KANBENCH|Sinhala voice (Dilu): %.1f s of speech in %.0f ms", seconds, Date().timeIntervalSince(start) * 1000))
        XCTAssertGreaterThan(seconds, 1.0, "The bundled Sinhala voice produced no speech")
    }

    /// Real phone photos (bench/real): what Kan would say, and which key phrases it got.
    private func realPhotos(_ reader: Reader) -> [String] {
        let dir = (Bundle(for: ReaderTests.self).resourcePath ?? "") + "/real"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: dir + "/truth.json")),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return ["", "Real photos: missing"] }
        var md = ["", "## Real photos", ""]
        for r in rows {
            let file = r["file"] as! String
            guard let img = UIImage(contentsOfFile: dir + "/" + file)?.cgImage else { continue }
            let lang: Lang = ["si": .sinhala, "ta": .tamil][r["lang"] as! String] ?? .english
            let c = reader.readChecked(img, lang: lang)
            let keys = r["key"] as! [String]
            let said = c.safe ? c.text.replacingOccurrences(of: "\n", with: " / ") + (c.partial ? " [+ some text was not clear]" : "") : "(not sure)"
            let hit = keys.filter { c.safe && norm(c.text).localizedCaseInsensitiveContains(norm($0)) }.count
            md.append("- \(file): \(hit)/\(keys.count) key phrases. Said: `\(said)` (\(c.confidence)% / \(c.confidence2)%)")
        }
        return md
    }
}
