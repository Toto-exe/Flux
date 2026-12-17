import AppKit

/// Cosa ha fatto l'ottimizzazione automatica: le ultime 30 azioni, solo sul Mac.
enum Diary {
    private static var file: URL { Plan.folder.appendingPathComponent("diario.txt") }

    static func add(_ text: String, now: Date = .now) {
        let line = now.formatted(date: .omitted, time: .shortened) + "  " + text
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        try? (recent(29) + [line]).joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
    }

    /// L'ultima app chiusa, se è successo nell'ultima ora.
    static func lastClosed(now: Date = .now) -> String? {
        guard let date = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date,
              now.timeIntervalSince(date) < 3600, let line = recent(1).last,
              let start = line.range(of: "  Chiusa "), !line.contains("Chiusa scheda"),
              let end = line.range(of: ": ", range: start.upperBound..<line.endIndex) else { return nil }
        let name = String(line[start.upperBound..<end.lowerBound])
        // Se l'hai riaperta, non dico più che l'ho chiusa.
        return NSWorkspace.shared.runningApplications.contains { $0.localizedName == name } ? nil : name
    }

    static func recent(_ count: Int) -> [String] {
        let lines = (try? String(contentsOf: file, encoding: .utf8))?.split(separator: "\n").map(String.init) ?? []
        return Array(lines.suffix(count))
    }
}
