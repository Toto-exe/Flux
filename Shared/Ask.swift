import Foundation

/// Capisce se il messaggio è un comando, una domanda o "chiudi qualcosa".
enum Ask: Equatable {
    case command(Plan.Reading), close(String), keep(String), unkeep(String), question

    /// Toglie le parole di contorno: «mai quell'app Spotify per favore» -> «spotify».
    static func appName(_ text: String) -> String {
        let filler: Set<String> = ["mai", "più", "piu", "quell", "quest", "quella", "questa", "quello", "questo", "l", "la", "lo",
            "il", "app", "applicazione", "per", "favore", "perfavore", "grazie", "mi", "raccomando", "adesso", "ora", "di", "che", "sto", "usando"]
        return text.split { " '’.,!?".contains($0) }.map(String.init).filter { !filler.contains($0) }.joined(separator: " ")
    }

    static func sort(_ text: String, now: Date = .now) -> Ask {
        let t = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        func match(_ pattern: String) -> Bool { t.range(of: pattern, options: .regularExpression) != nil }

        // «Non chiudere X», «lascia aperta X»: il resto della frase è il nome (può mancare).
        let asking = match("^(perch|come |quali|che |cosa )")
        if !asking, let verb = t.range(of: "\\b(non (mi )?(la |lo )?(chiudere|chiudermi|chiudi|chiudetemi)|(lascia|lasciami|tieni|tienimi) (sempre )?apert[ao])\\b",
                              options: .regularExpression) {
            return .keep(appName(String(t[verb.upperBound...])))
        }
        if let verb = t.range(of: "\\b(puoi (richiudere|chiudere di nuovo)|togli dalla lista)\\b", options: .regularExpression) {
            return .unkeep(appName(String(t[verb.upperBound...])))
        }

        if match("^(diagnos|analizz|analisi|controlla )") || match("(uso|usato) (di )?(più|piu|meno)") { return .question }
        if let verb = t.range(of: "^(puoi |mi )?(chiudi|chiudimi|chiudere) ", options: .regularExpression) {
            return .close(String(t[verb.upperBound...]))
        }
        if match("^(consumi|chi (sta )?consum(a|ando)( di più| la batteria| adesso)?|quanto (mi )?(resta|dura|rimane)( ancora)?( la batteria)?|autonomia)\\s*\\??$") {
            return .command(.status)
        }
        // "Quanto potrebbe durarmi scollegato?": rispondo con la stima vera.
        if match("quant.*(dur|rest|riman|autonomia)") && !match("cicl|anni|mesi|vita") && t.split(separator: " ").count <= 14 {
            return .command(.status)
        }
        let order = match("^(togli|disattiva|spegni|metti|attiva|accendi|annulla|cancella|reset|basta)\\b")
        let question = t.contains("?")
            || match("^(perch|come |cos['aè ]|che |qual|quant|quando |dove |chi |posso |devo |dovrei |conviene|meglio |è |e' |spiega|dimmi|consigli|aiut|secondo te)")
            || match("\\b(batteria|scaric|scald|lent|problema)")
        if question && !order { return .question }

        let reading = Plan.read(t, now: now)
        // Una frase lunga non è un comando, anche se contiene "casa" o "gioco".
        if reading == .unknown || (!order && t.split(separator: " ").count > 14) { return .question }
        return .command(reading)
    }
}
