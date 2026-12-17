import Foundation

/// Risparmio rigido di "Esco": resta acceso finché non lo toglie l'utente.
enum Strict {
    private static var file: URL { Plan.folder.appendingPathComponent("rigido") }
    static var on: Bool { FileManager.default.fileExists(atPath: file.path) }
    static func set(_ value: Bool) {
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        if value { try? Data().write(to: file) } else { try? FileManager.default.removeItem(at: file) }
    }
}

/// "Gioco" è a parte: si somma a Casa o a Esco. Dura 3 ore.
enum Gaming {
    private static var file: URL { Plan.folder.appendingPathComponent("gioco") }
    static var on: Bool {
        guard let text = try? String(contentsOf: file, encoding: .utf8), let end = Double(text) else { return false }
        return Date.now.timeIntervalSince1970 < end
    }
    static func set(_ value: Bool, from start: Date = .now) {
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        if value {
            let end = max(start, .now).addingTimeInterval(3 * 3600).timeIntervalSince1970
            try? String(end).write(to: file, atomically: true, encoding: .utf8)
        } else {
            try? FileManager.default.removeItem(at: file)
        }
    }
}

/// Cosa mi ha detto l'utente sulla sua giornata.
struct Plan: Codable, Equatable {
    enum Kind: String, Codable { case home, out, back, leave, game }
    var kind: Kind
    var time: Date?      // ora di rientro, di uscita o di inizio gioco
    var expires: Date

    static func make(_ kind: Kind, time: Date? = nil, now: Date = .now) -> Plan {
        let endOfDay = Calendar.current.startOfDay(for: now).addingTimeInterval(24 * 3600)
        var expires = endOfDay
        if kind == .game { expires = (time ?? now).addingTimeInterval(3 * 3600) }
        if kind == .back || kind == .leave, let time { expires = time }
        return Plan(kind: kind, time: time, expires: expires)
    }

    // File condiviso tra app e widget (il widget è in sandbox: serve la home vera).
    static var folder: URL {
        let home = String(cString: getpwuid(getuid()).pointee.pw_dir)
        return URL(fileURLWithPath: home).appendingPathComponent("Library/Application Support/BatteriaSana")
    }
    private static var file: URL { folder.appendingPathComponent("piano.json") }

    static func load(now: Date = .now) -> Plan? {
        guard let data = try? Data(contentsOf: file),
              let plan = try? JSONDecoder().decode(Plan.self, from: data),
              plan.expires > now, plan.kind != .game else { return nil }
        return plan
    }

    static func save(_ plan: Plan?) {
        if let plan, plan.kind == .game {      // non tocca Casa o Esco
            Gaming.set(true, from: plan.time ?? .now)
            return
        }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        guard let plan, let data = try? JSONEncoder().encode(plan) else {
            try? FileManager.default.removeItem(at: file)
            return
        }
        if plan.kind == .out || plan.kind == .back { Strict.set(true) }
        if plan.kind == .home { Strict.set(false) }      // Casa ed Esco si escludono
        try? data.write(to: file, options: .atomic)
    }

    // MARK: - Capire la frase

    enum Reading: Equatable { case plan(Plan), clear, stopSaving, stopGame, needTime, status, unknown }

    static func read(_ text: String, now: Date = .now) -> Reading {
        let t = text.lowercased()
        func has(_ words: String...) -> Bool {
            words.contains { t.range(of: "\\b" + $0, options: .regularExpression) != nil }
        }
        let time = parseTime(t, now: now)

        if has("annulla", "cancella", "reset") { return .clear }
        if has("togli", "disattiva", "spegni", "basta") && has("risparmio") { return .stopSaving }
        if has("metti", "attiva", "accendi") && has("risparmio") { return .plan(make(.out, now: now)) }
        if has("quanto", "autonomia", "consum") || has("chi sta") { return .status }
        if has("non gioco", "smetto di gioc", "finito di gioc") { return .stopGame }
        let game = Reading.plan(make(.game, time: time, now: now))
        if has("vado a gioc") { return game }
        if has("non esco") { return .plan(make(.home, now: now)) }
        if has("torno", "torner", "rientro", "arrivo") || (has("fuori", "via") && has("fino")) {
            guard let time else { return .needTime }
            return .plan(make(.back, time: time, now: now))
        }
        if has("esco", "parto", "vado", "fuori") {
            if let time { return .plan(make(.leave, time: time, now: now)) }
            return .plan(make(.out, now: now))
        }
        if has("casa") { return .plan(make(.home, now: now)) }
        if has("gioc", "gaming", "partita") { return game }
        return .unknown
    }

    static func parseTime(_ t: String, now: Date) -> Date? {
        func groups(_ pattern: String) -> [String]? {
            guard let re = try? NSRegularExpression(pattern: pattern),
                  let m = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else { return nil }
            return (0..<m.numberOfRanges).map { i in
                Range(m.range(at: i), in: t).map { String(t[$0]) } ?? ""
            }
        }
        if let g = groups("(?:tra|fra) (\\d{1,2}) or[ae]"), let h = Double(g[1]) {
            return now.addingTimeInterval(h * 3600)
        }
        let cal = Calendar.current
        var hour: Int, minute = 0
        if t.contains("mezzogiorno") { hour = 12 }
        else if t.contains("mezzanotte") { hour = 24 }
        else if let g = groups("\\b(\\d{1,2})(?:[:.](\\d{2})| e (mezza))?\\b"), let h = Int(g[1]), h <= 24 {
            hour = h
            minute = g[3] == "mezza" ? 30 : Int(g[2]) ?? 0
            guard minute < 60 else { return nil }
        } else { return nil }

        let start = cal.startOfDay(for: now)
        func date(_ h: Int) -> Date { start.addingTimeInterval(Double(h * 3600 + minute * 60)) }
        if date(hour) > now { return date(hour) }
        if hour < 12, date(hour + 12) > now { return date(hour + 12) }   // "alle 7" detto di pomeriggio
        return date(hour + 24)
    }
}
