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
        print("OK comandi e consigli in carica")
        let data = "Batteria 42%, a batteria; autonomia circa 3h 10. App aperte: Safari (ferma da 0 min), Xcode (ferma da 25 min). Limite di carica scelto 90%."
        for q in ["devo lavorare ancora 4 ore, ce la faccio?", "e cosa posso chiudere?", "che differenza c'è tra RAM e disco?", "che ricetta veloce posso fare per cena?", "e senza uova?"] {
            print("\nD:", q, "\nR:", await Brain.answer(q, data: data) ?? "(nessuna risposta)")
        }
    }
}
