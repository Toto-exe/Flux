import Foundation

struct Advice: Equatable {
    enum Tone { case good, warn, bad }
    var title: String
    var detail: String
    var tone: Tone
    var notify: Bool = false

    /// Consumo stimato con uso leggero, in punti percentuali all'ora.
    static let drainPerHour = 10.0

    static func make(level: Int, plugged: Bool, plan: Plan?, gaming: Bool = false, needsPermission: Bool = false,
                     limit: Int? = nil, usage: Usage? = nil, now: Date = .now) -> Advice {
        if needsPermission {
            return Advice(title: "Risparmio non attivo", detail: "Spegni e riaccendi Esco", tone: .warn)
        }
        let playing = gaming || plan?.kind == .game
        let advice = base(level: level, plugged: plugged, plan: plan, playing: playing, limit: limit, usage: usage, now: now)
        // Con un orario preciso tengo la frase che lo riporta.
        if plan?.time != nil { return advice }
        return advice.varied(level: level, plugged: plugged, usage: usage, gaming: playing, now: now)
    }

    private static func base(level: Int, plugged: Bool, plan: Plan?, playing: Bool, limit: Int?,
                             usage: Usage?, now: Date) -> Advice {
        let hour = Calendar.current.component(.hour, from: now)
        func clock(_ d: Date) -> String {
            let c = Calendar.current.dateComponents([.hour, .minute], from: d)
            return String(format: "%d:%02d", c.hour!, c.minute!)
        }
        func a(_ title: String, _ detail: String, _ tone: Tone = .good, notify: Bool = false) -> Advice {
            Advice(title: title, detail: detail, tone: tone, notify: notify)
        }

        // Fasce: 0 = fino a 20%, 1 = 21-40, 2 = 41-60, 3 = 61-80, 4 = oltre 80.
        let band = min(4, max(0, (level - 1) / 20))

        // Gioco: da solo, oppure insieme a Casa o a Esco.
        if playing {
            let away = plan?.kind == .out || plan?.kind == .back
            if plugged {
                switch band {
                case 0:  return a("Gioca attaccato", "Non staccare adesso", .warn)
                case 1, 2: return a("Gioca pure", "Intanto si ricarica")
                default: return a("Buona partita", "Tieni libere le prese d'aria")
                }
            }
            if away {
                return band <= 1 ? a("Meglio non giocare", "Sei fuori: ti serve la carica", .warn)
                                 : a("Partita breve", "Sei fuori: deve durare", .warn)
            }
            switch band {
            case 0:  return a("Prima attacca", "Così non arrivi alla fine", .bad, notify: true)
            case 1:  return a("Attacca e gioca", "Dura poco da staccato", .warn, notify: true)
            case 2:  return a("Meglio in presa", "Circa un'ora di gioco", .warn)
            case 3:  return a("Partita breve ok", "Per sessioni lunghe attacca")
            default: return a("Gioca pure", "Attacca sotto il 40%")
            }
        }

        switch plan?.kind {
        case .home:
            if plugged {
                switch band {
                case 0, 1: return a("Resta attaccato", "Fai il pieno con calma")
                case 2, 3: return a("Stai comodo", "Sale piano, lascialo lì")
                default:   return a("Sei a posto", (limit ?? 100) < 100 ? "Il limite la protegge" : "Puoi anche staccare")
                }
            }
            switch band {
            case 0:  return a("Attacca subito", "Sei quasi a secco", .bad, notify: true)
            case 1:  return a("Attacca ora", "Tanto sei a casa", .warn)
            case 2:  return a("Ancora un po'", "Attacca verso il 30%")
            case 3:  return a("Vai a batteria", "Hai margine per ore")
            default: return a("Goditela", "Non serve il caricatore")
            }
        case .game:
            break
        case .out:
            switch band {
            case 0:  return plugged ? a("Aspetta un po'", "Sei troppo scarico", .warn)
                                    : a("Attacca subito", "Non uscire così", .bad, notify: true)
            case 1:  return plugged ? a("Ancora un po'", "Sta salendo: resta attaccato")
                                    : a("Porta il caricatore", "Non ti basterà a lungo", .warn)
            case 2:  return plugged ? a("Ancora un po'", "Meglio salire sopra il 60%")
                                    : a("Uscita breve ok", "Per tutto il giorno no", .warn)
            case 3:  return a("Puoi andare", "Ti basta per qualche ora")
            default: return a("Vai tranquillo", "Hai un bel margine")
            }
        case .back:
            guard let time = plan?.time else { break }
            if plugged {
                return band >= 3 ? a("Già pronto", "Stacca pure, torni alle \(clock(time))")
                                 : a("Carica ora", "Stacca quando esci")
            }
            let left = level - Int((time.timeIntervalSince(now) / 3600 * (usage?.drain ?? drainPerHour)).rounded())
            if left >= 40 { return a("Nessun pensiero", "Alle \(clock(time)) avrai circa \(left)%") }
            if left >= 20 { return a("Ci arrivi", "Alle \(clock(time)) circa \(left)%") }
            if left > 0 { return a("Risparmia", "Chiudi le app pesanti", .warn) }
            return a("Non basta", "Porta il caricatore", .bad)
        case .leave:
            guard let time = plan?.time else { break }
            switch band {
            case 0:  return plugged ? a("Non staccare", "Fino alle \(clock(time))", .warn)
                                    : a("Attacca subito", "Esci alle \(clock(time))", .bad, notify: true)
            case 1, 2: return plugged ? a("Lascia in carica", "Fino alle \(clock(time))")
                                      : a("Attacca ora", "Prima delle \(clock(time))", .warn)
            default: return a("Sei pronto", "Esci pure alle \(clock(time))")
            }
        case nil:
            break
        }

        if !plugged && level <= 20 {
            return a("Carica ora", "Sei sotto il 20%", .bad, notify: true)
        }

        // Nessuna indicazione: decido in base all'ora.
        let night = hour >= 22 || hour < 6
        if plugged {
            if level > 85 {
                if let limit, limit < 100 { return a("Limite \(limit)% attivo", "Va bene così") }
                return a("Carica alta", "Imposta il limite a 90%", .warn)
            }
            if level >= 75 { return a("Livello ideale", night ? "Buonanotte" : "Va bene così") }
            return a("In carica", (limit ?? 100) < 100 ? "Si ferma da solo al \(limit!)%" : "Fermati verso il 90%")
        }
        if level <= 30 { return a("Carica presto", "Appena puoi", .warn) }
        if night && level < 50 { return a("Carica stanotte", "Per partire bene domani", .warn) }
        if hour >= 6 && hour < 11 && level < 50 { return a("Carica prima di uscire", "La giornata è lunga", .warn) }
        return a("Tutto bene", hour < 18 ? "Nessuna ricarica per ora" : "Ricarica al 30%")
    }
}
