import Foundation

/// Cosa ha fatto l'ottimizzazione automatica: le ultime 30 azioni, solo sul Mac.
enum Diary {
    private static var file: URL { Plan.folder.appendingPathComponent("diario.txt") }

    static func add(_ text: String, now: Date = .now) {
        let line = now.formatted(date: .omitted, time: .shortened) + "  " + text
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        try? (recent(29) + [line]).joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
    }

    static func recent(_ count: Int) -> [String] {
        let lines = (try? String(contentsOf: file, encoding: .utf8))?.split(separator: "\n").map(String.init) ?? []
        return Array(lines.suffix(count))
    }
}
