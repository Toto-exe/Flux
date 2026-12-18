// «Non chiudere» e conversazione con l'AI (non chiude niente):
// swiftc -parse-as-library Shared/*.swift App/Brain.swift Test/prova_chat.swift -o /tmp/prova_chat && /tmp/prova_chat
@main struct Prova {
    static func main() async {
        precondition(Ask.sort("non chiudere quell'app Spotify") == .keep("spotify"))
        precondition(Ask.sort("Non chiudere quell'app") == .keep(""))
        precondition(Ask.sort("lascia aperto Claude per favore") == .keep("claude"))
        precondition(Ask.sort("puoi richiudere Spotify") == .unkeep("spotify"))
        precondition(Ask.sort("chiudi roblox") == .close("roblox"))
        for kind in [Plan.Kind.out, .home, .leave, .game] {
            for level in stride(from: 5, through: 100, by: 5) {
                let a = Advice.make(level: level, plugged: true, plan: Plan.make(kind))
                precondition(a.title != "Porta il caricatore" && !a.title.hasPrefix("Attacca"), "\(kind) \(level) \(a.title)")
            }
        }
        func mode(_ w: Int, _ level: Int = 70, strict: Bool = false, home: Bool = false, gaming: Bool = false) -> Int {
            BatteryInfo.chargingMode(watts: w, level: level, strict: strict, home: home, gaming: gaming)
        }
        precondition(mode(94, gaming: true) == 2 && mode(96, home: true) == 2 && mode(94, strict: true, gaming: true) == 2)
        precondition(mode(94) == 0 && mode(67, home: true) == 0 && mode(67, gaming: true) == 0 && mode(94, strict: true) == 0)
        precondition(mode(30) == 0 && mode(30, 40) == 1 && mode(30, strict: true) == 1 && mode(30, 40, gaming: true) == 0)
        let now = [90, 70].map { Autonomy.minutes(BatteryInfo(level: $0, plugged: false, charging: false, minutesLeft: 420), usage: nil, average: 12) }
        precondition(now == [450, 350], "\(now)")
        precondition(Advice.make(level: 85, plugged: true, plan: nil, limit: 90).title == "Puoi staccare")
        print("OK comandi, consigli, modalità in carica e autonomia")
        let data = "Batteria 42%, a batteria; autonomia circa 3h 10. App aperte: Safari (ferma da 0 min), Xcode (ferma da 25 min). Limite di carica scelto 90%."
        for q in ["devo lavorare ancora 4 ore, ce la faccio?", "e cosa posso chiudere?", "che differenza c'è tra RAM e disco?", "che ricetta veloce posso fare per cena?", "e senza uova?"] {
            print("\nD:", q, "\nR:", await Brain.answer(q, data: data) ?? "(nessuna risposta)")
        }
    }
}
