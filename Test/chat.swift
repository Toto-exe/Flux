import Foundation

@main
struct ChatTest {
    static func main() async {
        for s in ["sto a casa", "sto a casa tutto il giorno", "guarda torno a casa per le 19", "esco", "gioco", "non gioco più",
                  "chi consuma?", "quanto mi resta?", "quanto potrebbe durarmi con la batteria scollegata?", "se stacco quanto dura?", "togli il risparmio", "metti il risparmio energetico", "chiudi roblox", "puoi chiudere le app pesanti?",
                  "la batteria si scarica in fretta quando gioco", "perché quando sono a casa il mac è lento?",
                  "quanti cicli regge?", "cosa provo a scrivere?"] {
            print("[\(s)] ->", Ask.sort(s))
        }
        for q in ["fa male tenerlo sempre attaccato?", "che differenza c'è tra RAM e disco?", "come faccio uno screenshot?",
                  "che tempo fa domani?", "mi consigli come studiare meglio al pc?", "quanto fa 17 per 23?",
                  "posso usare il mac mentre si carica?", "chi ha vinto ieri la partita?",
                  "che ricetta veloce posso fare per cena?", "e senza uova?", "la modalità risparmio rallenta il computer?",
                  "come faccio a liberare spazio sul Mac?", "qual è la capitale dell'Australia?"] {
            if let fact = Facts.answer(for: q) { print("\nD:", q, "\n(verificata) R:", fact); continue }
            let r = await Brain.answer(q, data: "sono le 16:00; batteria al 70%, a batteria; app più pesanti: Safari (CPU 12%).")
            print("\nD:", q, "\nR:", r ?? "(nessuna risposta)")
        }
    }
}
