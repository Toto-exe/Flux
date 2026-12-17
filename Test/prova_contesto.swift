import Foundation

@main
struct Prova {
    static func main() async {
        var c = ChatContext()
        c.limitChoice = 90; c.mode = "oggi sei a casa"
        c.energy = "Modalità energia: in carica prestazioni elevate, a batteria automatica, risparmio dal 50% in giù."
        c.closing = "Chiudo le app ferme a batteria dopo 15 minuti (10 con Esco) e in carica dopo 4 ore."
        c.keep = ["Impostazioni di Sistema", "FineTune", "Stats"]
        for q in ["quant'è il limite?", "a quanto è il limite di carica?", "80 o 90 è meglio come limite?",
                  "che impostazioni ho?", "quali app non chiudi?", "perché a batteria chiudi le app?", "in che modalità sono?",
                  "secondo te conviene cambiare le mie impostazioni per far durare di più la batteria?",
                  "con il risparmio come sto messo oggi?", "qual è il limite di velocità in autostrada?", "come faccio uno screenshot?"] {
            print("[\(q)] ->", c.answer(to: q) ?? "(passa al modello)")
        }
        for q in ["la batteria consuma di più con lo schermo luminoso?", "che ricetta veloce posso fare per cena?"] {
            print("\nD:", q, "\nR:", await Brain.answer(q, data: c.text) ?? "(nessuna risposta)")
        }
    }
}
