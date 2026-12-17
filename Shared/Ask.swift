import Foundation

/// Capisce se il messaggio è un comando, una domanda o "chiudi qualcosa".
enum Ask: Equatable {
    case command(Plan.Reading), close(String), question

    static func sort(_ text: String, now: Date = .now) -> Ask {
        let t = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        func match(_ pattern: String) -> Bool { t.range(of: pattern, options: .regularExpression) != nil }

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
