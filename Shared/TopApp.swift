import Foundation

/// Le app che stanno consumando di più, misurate dall'app e lette dal widget.
struct TopApp: Codable, Equatable {
    var pid: Int32
    var name: String
    var cpu: Int

    private static var file: URL { Plan.folder.appendingPathComponent("consumi.json") }

    static func load() -> [TopApp] {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([TopApp].self, from: $0) } ?? []
    }

    static func save(_ apps: [TopApp]) {
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(apps).write(to: file, options: .atomic)
    }

    /// Il widget non può chiudere le app: lascia la richiesta all'app.
    static func requestClose(_ pid: Int32) {
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        try? Data().write(to: Plan.folder.appendingPathComponent("chiudi-\(pid)"))
    }

    private static var resultFile: URL { Plan.folder.appendingPathComponent("esito.txt") }

    static func saveResult(_ text: String) {
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        try? text.write(to: resultFile, atomically: true, encoding: .utf8)
    }

    /// L'esito resta sul widget per un minuto e mezzo.
    static func result(now: Date = .now) -> String {
        guard let date = (try? FileManager.default.attributesOfItem(atPath: resultFile.path))?[.modificationDate] as? Date,
              now.timeIntervalSince(date) < 90 else { return "" }
        return (try? String(contentsOf: resultFile, encoding: .utf8)) ?? ""
    }
}
