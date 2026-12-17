import AppKit

struct Reply {
    var text: String
    var apps: [TopApp] = []
    var search: URL?
}

extension Monitor {
    /// Risposta della chat: comandi, dati veri del Mac, fatti controllati e domande libere.
    @MainActor
    func reply(to text: String) async -> Reply {
        switch Ask.sort(text) {
        case .command(let reading):
            let answer = say(text)
            return Reply(text: answer, apps: reading == .status ? Activity.shared.top : [])
        case .close(let name):
            return await closing(name)
        case .question:
            break
        }

        if text.lowercased().range(of: "cosa (hai|ha) (fatto|chiuso|ottimizzato|rallentato)|diario",
                                   options: .regularExpression) != nil {
            let done = Diary.recent(6)
            return Reply(text: done.isEmpty ? "Per ora non ho dovuto chiudere né rallentare niente."
                                            : "Ecco le ultime cose:\n" + done.joined(separator: "\n"))
        }

        refresh()
        let settings = context
        if let answer = settings.answer(to: text) { return Reply(text: answer) }

        let asked = text.lowercased()
        func wants(_ pattern: String) -> Bool { asked.range(of: pattern, options: .regularExpression) != nil }
        if wants("diagnos|analizz|analisi|controlla (tutto|le app|i processi|a fondo)|cosa (è|e') (acceso|aperto)") {
            let items = Diagnosis.items()
            let buttons = items.filter(\.menuBar).prefix(4).map { TopApp(pid: $0.pid, name: $0.name, cpu: $0.cpu) }
            return Reply(text: Diagnosis.text(items), apps: Array(buttons))
        }
        if wants("(cosa|quali app|che app).*(uso|usato) (di )?(più|piu|meno|spesso)|le mie app") {
            return Reply(text: Memory.ranking)
        }

        Activity.shared.measureNow()
        if Facts.isAboutDrain(text) { return drainReply(text) }
        if let fact = Facts.answer(for: text) { return Reply(text: fact) }

        var components = URLComponents(string: "https://www.google.com/search")!
        components.queryItems = [URLQueryItem(name: "q", value: text)]
        // Le impostazioni vanno al modello solo se la domanda le riguarda, altrimenti le mescola a caso.
        let aboutSettings = wants("limite|impostazion|modalit|chiud|flux|\\besco\\b|in casa|risparmio")
        if let answer = await Brain.answer(text, data: aboutSettings ? snapshot + " " + settings.text : snapshot) {
            return Reply(text: answer, search: components.url)
        }
        return Reply(text: "A questo non so rispondere con certezza da qui. Puoi controllare online.",
                     search: components.url)
    }

    /// Le impostazioni date nell'app, rilette ora.
    @MainActor
    var context: ChatContext {
        var c = ChatContext()
        c.limitChoice = limitChoice
        c.limitWanted = wantedLimit
        c.limitSet = limit
        let hour = { (date: Date?) in date?.formatted(date: .omitted, time: .shortened) ?? "" }
        switch plan?.kind {
        case .home: c.mode = "oggi sei a casa"
        case .out: c.mode = "sei fuori (Esco)"
        case .back: c.mode = "sei fuori, rientri alle \(hour(plan?.time))"
        case .leave: c.mode = "esci alle \(hour(plan?.time))"
        default: break
        }
        c.gaming = Gaming.on
        c.saving = Strict.on

        let energy = Energy.shared
        let names = ["automatica", "risparmio energetico", "prestazioni elevate"]
        if !energy.allowed {
            c.energy = "Il risparmio energia non è ancora attivato nelle impostazioni."
        } else if energy.enabled {
            c.energy = "Modalità energia: in carica \(names[min(max(energy.onPower, 0), 2)]), a batteria \(names[min(max(energy.onBattery, 0), 2)])"
                + (energy.saveWhenLow ? ", risparmio dal 50% in giù." : ".")
        } else {
            c.energy = "La modalità energia non la cambio in automatico."
        }

        let cleaner = Cleaner.shared
        if !energy.allowed { c.tips.append("attiva il risparmio energia in Preferenze") }
        else {
            if !energy.enabled { c.tips.append("accendi il cambio modalità in automatico") }
            else if !energy.saveWhenLow { c.tips.append("accendi il risparmio dal 50% in giù") }
            if !energy.shortScreen { c.tips.append("spegni lo schermo dopo 3 minuti a batteria") }
            if !energy.napOff { c.tips.append("ferma Power Nap a batteria") }
        }
        if !cleaner.auto { c.tips.append("accendi la chiusura delle app ferme a batteria") }
        var closing: [String] = []
        if cleaner.auto { closing.append("a batteria dopo 15 minuti (10 con Esco)") }
        if cleaner.enabled { closing.append("in carica dopo \(cleaner.hours) ore") }
        c.closing = closing.isEmpty ? "La chiusura automatica delle app è spenta."
                                    : "Chiudo le app ferme " + closing.joined(separator: " e ") + "."
        let running = cleaner.apps.filter { !cleaner.closes($0) }.compactMap(\.localizedName)
        c.keep = running + ["FineTune", "Stats"].filter { name in !running.contains(name) }

        if let info, let advice {
            c.forecast = "Consiglio di adesso: \(advice.title), \(advice.detail). " + Autonomy.sentence(info, usage: Usage.load())
        }
        return c
    }

    /// Quello che il Mac sa in questo momento.
    private var snapshot: String {
        var parts = ["sono le \(Date.now.formatted(date: .omitted, time: .shortened))"]
        if let info {
            parts.append("batteria al \(info.level)%, " + (info.plugged ? "collegato alla corrente" : "a batteria"))
            parts.append("autonomia scollegato circa " + Autonomy.time(info, usage: Usage.load()))
        }
        let top = Activity.shared.top.map { "\($0.name) (CPU \($0.cpu)%)" }
        parts.append(top.isEmpty ? "nessuna app sta consumando molto" : "app più pesanti: " + top.joined(separator: ", "))
        return parts.joined(separator: "; ") + "."
    }

    private func drainReply(_ text: String) -> Reply {
        let top = Activity.shared.top
        var answer: String
        if top.isEmpty {
            answer = "In questo momento nessuna app sta lavorando molto."
        } else {
            answer = "Adesso lavorano di più: " + top.map { "\($0.name) (CPU \($0.cpu)%)" }.joined(separator: ", ")
                + ". Chiudi quelle che non ti servono."
        }
        if let hog = Activity.shared.hog {
            answer += " Anche un processo di macOS (\(hog.name)) sta lavorando molto: di solito si ferma da solo."
        }
        if let info { answer += " " + Autonomy.sentence(info, usage: Usage.load()) }
        if text.lowercased().contains("scald") {
            answer += " Tienilo su una superficie rigida, senza coprire le prese d'aria."
        } else {
            answer += " Pesano anche videochiamate, giochi, video e molte schede del browser."
        }
        return Reply(text: answer, apps: top)
    }

    /// "Chiudi Roblox": è già un ordine, chiudo subito. L'app può chiedere di salvare.
    @MainActor
    private func closing(_ name: String) async -> Reply {
        let words = name.trimmingCharacters(in: CharacterSet(charactersIn: " .!?"))
        let running = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.bundleIdentifier != Bundle.main.bundleIdentifier
        }
        let generic = words.range(of: "\\bapp\\b|tutto|pesant|inutil|consum", options: .regularExpression) != nil
        let targets: [NSRunningApplication]
        if generic {
            // Solo quelle che lavorano, mai quelle importanti o quella che sto usando.
            Activity.shared.measureNow()
            let heavy = Set(Activity.shared.top.filter { $0.cpu >= 5 }.map(\.pid))
            targets = running.filter { heavy.contains($0.processIdentifier) && !$0.isActive && Cleaner.shared.closes($0) }
        } else {
            targets = running.filter { $0.localizedName?.localizedCaseInsensitiveContains(words) == true }
        }
        var results: [String] = []
        for target in targets { results.append(await Activity.shared.close(target.processIdentifier).text) }
        if !results.isEmpty { return Reply(text: results.joined(separator: "\n")) }
        if generic { return Reply(text: "Non c'è niente di pesante da chiudere. Le app importanti le lascio aperte.") }
        return Reply(text: "Non trovo «\(words)» tra le app aperte.")
    }
}
