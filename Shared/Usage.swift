import AppKit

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
    /// % all'ora con cui faccio il conto: la media imparata, corretta da quello che consumo adesso.
    static func rate(_ info: BatteryInfo, usage: Usage?, average: Double? = Usage.average) -> Double? {
        guard !info.plugged, let drain = usage?.drain else { return average }
        return average.map { ($0 + drain) / 2 } ?? drain
    }

    /// Sempre carica diviso consumo: al 70% dà per forza meno che al 90%.
    /// La stima istantanea di macOS la uso solo finché non ho imparato niente.
    static func minutes(_ info: BatteryInfo, usage: Usage?, average: Double? = Usage.average) -> Int {
        let total = rate(info, usage: usage, average: average).map { Int(Double(info.level) / max($0, 1) * 60) }
            ?? info.minutesLeft ?? Int(Double(info.level) / 10 * 60)
        return max(total - info.elapsed, 1)
    }

    /// Vero finché non ho mai misurato i consumi.
    static func isRough(_ info: BatteryInfo, usage: Usage?) -> Bool {
        info.minutesLeft == nil && Usage.average == nil && usage?.drain == nil
    }

    static func time(_ info: BatteryInfo, usage: Usage?) -> String {
        let minutes = minutes(info, usage: usage) / 5 * 5      // a passi di 5: di più sarebbe finta precisione
        if minutes >= 1200 { return "oltre 20h" }
        return minutes >= 60 ? "\(minutes / 60)h \(String(format: "%02d", minutes % 60))" : "\(minutes) min"
    }

    /// "5:40", per il numero grande del widget.
    static func clock(_ info: BatteryInfo, usage: Usage?) -> String {
        let minutes = min(minutes(info, usage: usage) / 5 * 5, 1200)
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
    /// Frasi nate da come sto usando il Mac: l'app davanti, il consumo rispetto al solito, l'ultima chiusura.
    static func habits(plugged: Bool, usage: Usage?, now: Date, apps: [Memory.App]? = nil,
                       average: Double? = Usage.average, last: String? = Diary.lastClosed()) -> [String] {
        var phrases: [String] = []
        if let app = usage?.app {
            let top = (apps ?? Memory.fresh()).sorted { $0.seconds > $1.seconds }.prefix(3)
            if top.contains(where: { $0.name == app && $0.seconds >= 3600 }) { phrases.append("\(app) è tra le più usate") }
        }
        if !plugged, let drain = usage?.drain, let average {
            if drain > average * 1.3 { phrases.append("Consumi più del solito") }
            if drain < average * 0.7 { phrases.append("Consumi meno del solito") }
        }
        if let last { phrases.append("Ho chiuso \(last) per te") }
        return phrases
    }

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
        let open = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.count
        if !plugged && open >= 6 { pool.append("\(open) app aperte adesso") }
        if !plugged, let drain = usage?.drain, drain > 8, drain <= 12 { pool.append("Consumi nella norma") }
        if let app = usage?.app, usage?.heavy != true, app != "Finder", app != "Flux" { pool.append("\(app) consuma poco") }
        if tone == .good { pool.append(plugged ? "Energia in arrivo" : "Tengo d'occhio io") }
        pool += Self.habits(plugged: plugged, usage: usage, now: now)
        // Cambia ogni 5 minuti, quando cambia la carica o quando passo a un'altra app; uguale per app e widget.
        let app = usage?.app?.unicodeScalars.reduce(0) { $0 + Int($1.value) } ?? 0
        var seed = Int(now.timeIntervalSince1970 / 300) + level / 5 + app
        // Se c'è un avviso, una volta su due resta la frase principale.
        if tone != .good { seed = seed % 2 == 0 ? 0 : seed / 2 }
        var result = self
        result.detail = pool[seed % pool.count]
        return result
    }
}
