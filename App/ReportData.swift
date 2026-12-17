import Foundation

/// I dati del resoconto. Solo numeri, pochi kilobyte, e restano sul Mac.
struct ReportData: Codable, Equatable {
    struct Sample: Codable, Equatable {
        var t: Date
        var level: Int
        var plugged: Bool
    }
    var samples: [Sample] = []          // uno ogni 5 minuti, ultime 24 ore
    var day = Date.distantPast          // il giorno dei totali qui sotto
    var used = 0                        // punti di batteria consumati oggi
    var lastLevel: Int?
    var apps: [String: Double] = [:]    // joule del processore per app, oggi a batteria
    var saved = 0.0                     // joule risparmiati chiudendo app (stima)
    var closed: [String] = []           // app chiuse da Flux oggi

    /// MacBook Pro 14": circa 70 Wh.
    static func percent(_ joules: Double) -> Double { joules / (70 * 3600) * 100 }

    mutating func add(level: Int, plugged: Bool, at now: Date) {
        let today = Calendar.current.startOfDay(for: now)
        if today != day {
            day = today
            used = 0; apps = [:]; saved = 0; closed = []
        }
        if !plugged, let lastLevel, level < lastLevel { used += lastLevel - level }
        lastLevel = level
        let last = samples.last
        if last == nil || last?.plugged != plugged || now.timeIntervalSince(last!.t) >= 300 {
            samples.append(Sample(t: now, level: level, plugged: plugged))
        }
        samples.removeAll { now.timeIntervalSince($0.t) > 86400 }
    }

    struct Tip: Equatable, Identifiable {
        var symbol: String
        var text: String
        var good = false
        var id: String { text }
    }

    /// Dove la ricarica poteva andare meglio nelle ultime 24 ore.
    var tips: [Tip] {
        guard !samples.isEmpty else { return [] }
        var result: [Tip] = []
        if let low = samples.filter({ !$0.plugged }).map(\.level).min(), low < 20 {
            result.append(Tip(symbol: "battery.25percent",
                              text: "Sei sceso al \(low)%. Meglio attaccare verso il 20-30%."))
        }
        // Tempo fermo in carica quasi al massimo, anche mentre il Mac dormiva.
        var full = 0.0
        for (a, b) in zip(samples, samples.dropFirst()) where a.plugged && b.plugged && a.level >= 95 {
            full += min(b.t.timeIntervalSince(a.t), 43200)
        }
        if full >= 7200 {
            result.append(Tip(symbol: "powerplug",
                              text: "È rimasto collegato \(Int(full / 3600)) ore sopra il 95%. Per tutti i giorni meglio fermarsi all'80-90%."))
        } else if samples.contains(where: { $0.plugged && $0.level >= 99 }) {
            result.append(Tip(symbol: "battery.100percent",
                              text: "Hai caricato fino al 100%: serve solo se devi stare fuori a lungo."))
        }
        if result.isEmpty {
            result.append(Tip(symbol: "checkmark.circle.fill",
                              text: "Ricarica fatta bene: mai sotto il 20% e mai al 100%.", good: true))
        }
        return result
    }

    struct Point: Identifiable {
        var id: Int
        var t: Date
        var level: Int
        var plugged: Bool
        var segment: Int
    }

    /// La linea si spezza quando attacco, stacco o il Mac ha dormito.
    var points: [Point] {
        var segment = 0
        return samples.enumerated().map { i, s in
            if i > 0, s.plugged != samples[i - 1].plugged || s.t.timeIntervalSince(samples[i - 1].t) > 900 { segment += 1 }
            return Point(id: i, t: s.t, level: s.level, plugged: s.plugged, segment: segment)
        }
    }

    struct AppUse: Identifiable {
        var name: String
        var percent: Double
        var id: String { name }
    }

    /// Le cinque che hanno consumato di più, le altre insieme.
    var topApps: [AppUse] {
        let sorted = apps.sorted { $0.value > $1.value }
        var result = sorted.prefix(5).map { AppUse(name: $0.key, percent: Self.percent($0.value)) }
        let rest = sorted.dropFirst(5).reduce(0) { $0 + $1.value }
        if rest > 0 { result.append(AppUse(name: "Tutto il resto", percent: Self.percent(rest))) }
        return result
    }
}
