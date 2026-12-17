import Foundation

/// Come sto usando il Mac adesso. Resta solo sul computer.
struct Usage: Codable, Equatable {
    var drain: Double?     // % all'ora, misurato a batteria
    var app: String?       // app in primo piano
    var heavy = false      // app che consuma molto

    private static var file: URL { Plan.folder.appendingPathComponent("uso.json") }

    static func load() -> Usage? {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Usage.self, from: $0) }
    }

    func save() {
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(self).write(to: Self.file, options: .atomic)
    }

    /// Consumo medio a batteria (% all'ora), imparato col tempo: serve anche quando è in carica.
    /// Una media per la modalità normale e una per il risparmio: consumano diversamente.
    private static var averageFile: URL {
        Plan.folder.appendingPathComponent(ProcessInfo.processInfo.isLowPowerModeEnabled ? "media-risparmio.txt" : "media.txt")
    }

    static var average: Double? {
        func read(_ url: URL) -> Double? { (try? String(contentsOf: url, encoding: .utf8)).flatMap(Double.init) }
        return read(averageFile) ?? read(Plan.folder.appendingPathComponent("media.txt"))
    }

    static func learn(_ sample: Double) {
        guard sample > 1, sample < 60 else { return }
        let old = (try? String(contentsOf: averageFile, encoding: .utf8)).flatMap(Double.init)
        let value = old.map { $0 * 0.95 + sample * 0.05 } ?? sample
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        try? String(value).write(to: averageFile, atomically: true, encoding: .utf8)
    }
}

/// Quanto può durare la batteria scollegata.
enum Autonomy {
    static func minutes(_ info: BatteryInfo, usage: Usage?) -> Int {
        if let left = info.minutesLeft { return left }
        // In carica (o appena staccato) uso il mio consumo medio.
        let drain = (info.plugged ? nil : usage?.drain) ?? Usage.average ?? 10
        return Int(Double(info.level) / max(drain, 1) * 60)
    }

    /// Vero finché non ho mai misurato i consumi.
    static func isRough(_ info: BatteryInfo, usage: Usage?) -> Bool {
        info.minutesLeft == nil && Usage.average == nil && usage?.drain == nil
    }

    static func time(_ info: BatteryInfo, usage: Usage?) -> String {
        // Al minuto se la stima è di macOS, altrimenti a passi di 10.
        let step = info.minutesLeft == nil ? 10 : 1
        let minutes = minutes(info, usage: usage) / step * step
        if minutes >= 1200 { return "oltre 20h" }
        return minutes >= 60 ? "\(minutes / 60)h \(String(format: "%02d", minutes % 60))" : "\(minutes) min"
    }

    /// "5:40", per il numero grande del widget.
    static func clock(_ info: BatteryInfo, usage: Usage?) -> String {
        let step = info.minutesLeft == nil ? 10 : 1
        let minutes = min(minutes(info, usage: usage) / step * step, 1200)
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    static func short(_ info: BatteryInfo, usage: Usage?) -> String {
        "≈ \(time(info, usage: usage)) " + (info.plugged ? "se stacchi" : "rimaste")
    }

    static func sentence(_ info: BatteryInfo, usage: Usage?) -> String {
        let time = time(info, usage: usage)
        let text = info.plugged ? "Se stacchi adesso dovrebbe durare circa \(time)."
                                : "Scollegato dovrebbe durare ancora circa \(time)."
        return isRough(info, usage: usage) ? text + " È una prima stima: migliora dopo un po' di uso a batteria." : text
    }
}

extension Advice {
    /// Sceglie il dettaglio tra più frasi, in base a consumo, app, ora e fascia.
    func varied(level: Int, plugged: Bool, usage: Usage?, gaming: Bool, now: Date) -> Advice {
        var pool = [detail]
        let hour = Calendar.current.component(.hour, from: now)
        if !plugged, let usage {
            if let drain = usage.drain {
                if drain >= 18 { pool.append("Consumi alti: \(Int(drain))% all'ora") }
                if drain <= 8 { pool.append("Consumi leggeri") }
            }
            if usage.heavy, let app = usage.app {
                pool.append("\(app) consuma parecchio")
                if !gaming { pool.append("Chiudi \(app) se non serve") }
            }
        }
        if tone == .good {
            if plugged {
                if level >= 80 { pool.append("La batteria ringrazia") }
                else { pool.append("Sta facendo il pieno") }
                if usage?.heavy == true { pool.append("Lasciale spazio per respirare") }
            } else {
                if hour < 12 { pool.append("Buon inizio di giornata") }
                if hour >= 22 { pool.append("Si è fatto tardi, riposa anche tu") }
                if level > 60 { pool.append("Chiudi ciò che non usi") }
            }
        }
        // Cambia ogni 20 minuti o quando cambia la carica; uguale per app e widget.
        let seed = Int(now.timeIntervalSince1970 / 1200) + level / 5
        var result = self
        result.detail = pool[seed % pool.count]
        return result
    }
}
