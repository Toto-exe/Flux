import Foundation

/// Memoria piccola (pochi KB, solo sul Mac): quanto e quando uso ogni app.
enum Memory {
    struct App: Codable, Equatable {
        var name: String
        var seconds: Int
        var last: Date
    }

    private static var file: URL { Plan.folder.appendingPathComponent("uso-app.json") }
    static var all: [String: App] = load()

    private static func load() -> [String: App] {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([String: App].self, from: $0) } ?? [:]
    }

    /// Riletta dal disco: il widget resta acceso a lungo.
    static func fresh() -> [App] { Array(load().values) }

    static func note(_ id: String, name: String, seconds: Int = 0, now: Date = .now) {
        var app = all[id] ?? App(name: name, seconds: 0, last: now)
        app.seconds += seconds
        app.last = now
        all[id] = app
    }

    /// Tengo al massimo 80 app, viste negli ultimi 60 giorni.
    static func save(now: Date = .now) {
        let recent = all.filter { now.timeIntervalSince($0.value.last) < 60 * 86400 }
            .sorted { $0.value.last > $1.value.last }.prefix(80)
        all = Dictionary(uniqueKeysWithValues: recent.map { ($0.key, $0.value) })
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(all).write(to: file, options: .atomic)
    }

    static func time(_ seconds: Int) -> String {
        let minutes = seconds / 60
        return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes) min"
    }

    static var ranking: String {
        let list = all.values.filter { $0.seconds >= 60 }.sorted { $0.seconds > $1.seconds }
        guard !list.isEmpty else { return "Sto ancora imparando: ho iniziato da poco a segnare cosa usi." }
        let row = { (a: App) in "\(a.name): \(time(a.seconds))" }
        var text = "Usi di più: " + list.prefix(3).map(row).joined(separator: ", ") + "."
        if list.count > 3 { text += "\nUsi di meno: " + list.suffix(min(3, list.count - 3)).map(row).joined(separator: ", ") + "." }
        return text
    }
}
