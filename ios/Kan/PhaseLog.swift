import UIKit

/// Test log, same columns as the Android app. No photos and no text are stored.
final class PhaseLog {
    static let header = "time,phone,android,event,lang,aim_ms,capture_ms,ocr_ms,total_ms,chars,confidence,outcome,battery_pct,battery_temp_c,confidence2,reads_match"
    let url: URL

    init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        url = dir.appendingPathComponent("kan-phase0-log.csv")
        if (try? String(contentsOf: url, encoding: .utf8))?.components(separatedBy: "\n").first != PhaseLog.header {
            try? (PhaseLog.header + "\n").write(to: url, atomically: true, encoding: .utf8)
        }
        UIDevice.current.isBatteryMonitoringEnabled = true
    }

    func write(_ event: String, _ lang: Lang, aimMs: Int = 0, captureMs: Int = 0, ocrMs: Int = 0, totalMs: Int = 0,
               chars: Int = 0, confidence: Int = 0, outcome: String = "", confidence2: Int = 0, agree: Bool = false) {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm:ss"; f.locale = Locale(identifier: "en_US_POSIX")
        var sys = utsname(); uname(&sys)
        let model = withUnsafePointer(to: &sys.machine) { $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) } }
        let pct = UIDevice.current.batteryLevel < 0 ? -1 : Int(UIDevice.current.batteryLevel * 100)
        // The "android" column holds the OS version on iPhone; iOS does not report battery temperature.
        let line = "\(f.string(from: Date())),Apple \(model),iOS \(UIDevice.current.systemVersion),\(event),\(lang.tess),\(aimMs),\(captureMs),\(ocrMs),\(totalMs),\(chars),\(confidence),\(outcome),\(pct),,\(confidence2),\(agree ? 1 : 0)\n"
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); try? h.close() }
    }
}
