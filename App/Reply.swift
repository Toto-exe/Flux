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
        case .command(let reading) where reading != .status:
            return Reply(text: say(text))
        case .close(let name):
            return await closing(name)
        case .keep(let name):
            return keeping(name)
        case .unkeep(let name):
            return unkeeping(name)
        default:
            break
        }

        refresh()
        let asked = text.lowercased()
        func wants(_ pattern: String) -> Bool { asked.range(of: pattern, options: .regularExpression) != nil }
        // La diagnosi è un elenco con i tasti per chiudere, non una chiacchierata.
        if wants("^(diagnosi|diagnostica|controlla (tutto|a fondo))") {
            let items = Diagnosis.items()
            let buttons = items.filter(\.menuBar).prefix(4).map { TopApp(pid: $0.pid, name: $0.name, cpu: $0.cpu) }
            return Reply(text: Diagnosis.text(items), apps: Array(buttons))
        }

        Activity.shared.measureNow()
        let settings = context
        var components = URLComponents(string: "https://www.google.com/search")!
        components.queryItems = [URLQueryItem(name: "q", value: text)]
        let buttons = Facts.isAboutDrain(text) ? Activity.shared.top : []
        // Al modello del Mac do sempre tutto il contesto; a quello nel cloud solo se la domanda riguarda Flux o la batteria.
        let full = [snapshot, settings.text, usageContext(settings)].joined(separator: " ")
        if let answer = await Brain.answer(text, data: full, cloudData: snapshot + " " + settings.text) {
            return Reply(text: answer, apps: buttons, search: components.url)
        }

        // Senza intelligenza artificiale restano le risposte pronte.
        if let answer = settings.answer(to: text) ?? Facts.answer(for: text) { return Reply(text: answer) }
        if Facts.isAboutDrain(text) { return drainReply(text) }
        if let info, wants("dur|rest|riman|autonomia") { return Reply(text: Autonomy.sentence(info, usage: Usage.load())) }
        return Reply(text: "Adesso l'intelligenza artificiale del Mac non risponde. Puoi controllare online.",
                     search: components.url)
    }

    /// Come uso il Mac: serve al modello per consigliare su misura.
    private func usageContext(_ settings: ChatContext) -> String {
        let open = Cleaner.shared.apps.prefix(8).map {
            "\($0.localizedName ?? "App") (ferma da \(Int(Cleaner.shared.idle($0) / 60)) min)"
        }
        // Gli indirizzi delle schede chiuse non li passo.
        let done = Diary.recent(12).filter { !$0.contains("Chiusa scheda") }.suffix(4)
        var parts = ["App aperte: " + (open.isEmpty ? "nessuna" : open.joined(separator: ", ")) + ".", Memory.ranking]
        if !done.isEmpty { parts.append("Ultime cose fatte da Flux: " + done.joined(separator: "; ") + ".") }
        if !settings.tips.isEmpty { parts.append("Per durare di più si può ancora: " + settings.tips.joined(separator: "; ") + ".") }
        return parts.joined(separator: " ")
    }

    /// «Non chiudere X»: cerco l'app tra quelle aperte (poi tra le installate) e la metto nella lista.
    private func keeping(_ name: String) -> Reply {
        let cleaner = Cleaner.shared
        // Senza nome intendo l'ultima che hai usato.
        let app = name.isEmpty ? cleaner.apps.first : openApp(name)
        if let app, let url = app.bundleURL {
            cleaner.add([url])
            let title = app.localizedName ?? "L'app"
            return Reply(text: "\(title) è aperta: non la chiudo più. È nella lista in Preferenze"
                         + (name.isEmpty ? " (ho preso l'ultima che hai usato: se era un'altra, scrivimi il nome)." : "."))
        }
        let folders = ["/Applications", "/System/Applications", "/System/Applications/Utilities", NSHomeDirectory() + "/Applications"]
        for folder in folders where !name.isEmpty {
            let files = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
            if let file = files.first(where: { $0.hasSuffix(".app") && $0.localizedCaseInsensitiveContains(name) }) {
                cleaner.add([URL(fileURLWithPath: folder + "/" + file)])
                return Reply(text: "\(file.dropLast(4)) adesso non è aperta, ma l'ho messa nella lista: non la chiuderò.")
            }
        }
        return Reply(text: name.isEmpty ? "Quale app? Scrivimi «non chiudere» e il nome." : "Non trovo un'app che si chiami «\(name)».")
    }

    private func unkeeping(_ name: String) -> Reply {
        let cleaner = Cleaner.shared
        guard !name.isEmpty, let id = cleaner.keep.first(where: { KeepList.name($0).localizedCaseInsensitiveContains(name) })
        else { return Reply(text: name.isEmpty ? "Quale app devo togliere dalla lista?" : "«\(name)» non è nella lista.") }
        cleaner.remove(id)
        return Reply(text: "Ho tolto \(KeepList.name(id)) dalla lista: se resta ferma la chiudo.")
    }

    private func openApp(_ name: String) -> NSRunningApplication? {
        NSWorkspace.shared.runningApplications.first {
            $0.bundleIdentifier != Bundle.main.bundleIdentifier && $0.activationPolicy != .prohibited
                && $0.localizedName?.localizedCaseInsensitiveContains(name) == true
        }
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
            c.energy = "Modalità energia: in carica la sceglie Flux in base ad alimentatore e modalità (elevate solo con Gioco o Casa da 90 W), a batteria \(names[min(max(energy.onBattery, 0), 2)])"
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
        if cleaner.auto { closing.append("a batteria dopo \(cleaner.minutes) minuti (\(cleaner.outMinutes) con Esco)") }
        if cleaner.enabled { closing.append("in carica dopo \(cleaner.hours) ore") }
        c.closing = closing.isEmpty ? "La chiusura automatica delle app è spenta."
                                    : "Chiudo le app ferme " + closing.joined(separator: " e ") + "."
        c.keep = cleaner.keep.map(KeepList.name)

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
