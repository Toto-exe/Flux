import Foundation

/// Statistiche di lungo periodo: consumo per giorno e ogni ricarica (da quando attacco a quando stacco).
/// Solo numeri, restano sul Mac.
final class Stats: ObservableObject {
    static let shared = Stats()

    struct Session: Codable, Equatable {
        var start: Date
        var end: Date
        var from: Int      // % quando ho attaccato
        var to: Int        // % quando ho staccato
    }

    struct Saved: Codable {
        var since = Date.now
        var days: [String: Int] = [:]          // punti di batteria consumati per giorno
        var sessions: [Session] = []
        var lastLevel: Int?
        var lastPlugged: Bool?
        var openStart: Date?
        var openFrom: Int?
    }

    @Published private(set) var data: Saved
    private var lastSave = Date.distantPast
    private static var file: URL { Plan.folder.appendingPathComponent("statistiche.json") }

    private init() {
        data = (try? Data(contentsOf: Self.file)).flatMap { try? JSONDecoder().decode(Saved.self, from: $0) } ?? Saved()
    }

    static func key(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func add(level: Int, plugged: Bool, at now: Date = .now) {
        var changed = false
        if !plugged, let last = data.lastLevel, level < last, data.lastPlugged == false {
            data.days[Self.key(now), default: 0] += last - level
            changed = true
        }
        if data.lastPlugged != plugged {
            if plugged {
                data.openStart = now; data.openFrom = level
            } else if let start = data.openStart, let from = data.openFrom, now.timeIntervalSince(start) >= 120 {
                data.sessions.append(Session(start: start, end: now, from: from, to: level))
                data.sessions = Array(data.sessions.suffix(400))
                data.openStart = nil; data.openFrom = nil
            }
            changed = true
        }
        // Se l'app era chiusa mentre attaccavo, la prima lettura vale come inizio.
        if plugged, data.openStart == nil { data.openStart = now; data.openFrom = level }
        data.lastLevel = level
        data.lastPlugged = plugged
        guard changed || now.timeIntervalSince(lastSave) > 600 else { return }
        lastSave = now
        save()
        DispatchQueue.main.async { self.objectWillChange.send() }
    }

    private func save() {
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(data).write(to: Self.file, options: .atomic)
    }

    func reset() {
        data = Saved()
        save()
    }

    enum Period: String, CaseIterable, Identifiable {
        case day = "Oggi", week = "7 giorni", all = "Sempre"
        var id: String { rawValue }
    }

    struct Summary {
        var used: Int
        var perDay: [(day: String, used: Int)]
        var sessions: Int
        var averageFrom: Int?
        var averageTo: Int?
        var averageHours: Double?
    }

    func summary(_ period: Period, now: Date = .now) -> Summary {
        let cutoff: Date = switch period {
        case .day: Calendar.current.startOfDay(for: now)
        case .week: Calendar.current.startOfDay(for: now).addingTimeInterval(-6 * 86400)
        case .all: .distantPast
        }
        let first = Self.key(cutoff)
        let days = data.days.filter { period == .all || $0.key >= first }.sorted { $0.key < $1.key }
        let list = data.sessions.filter { $0.end >= cutoff }
        func mean(_ values: [Int]) -> Int? { values.isEmpty ? nil : Int((Double(values.reduce(0, +)) / Double(values.count)).rounded()) }
        let hours = list.isEmpty ? nil : list.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) } / Double(list.count) / 3600
        return Summary(used: days.reduce(0) { $0 + $1.value }, perDay: days.map { ($0.key, $0.value) },
                       sessions: list.count, averageFrom: mean(list.map(\.from)), averageTo: mean(list.map(\.to)),
                       averageHours: hours)
    }
}
