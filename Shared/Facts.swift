import Foundation

/// Risposte controllate sulle pagine di supporto Apple: valgono anche senza il modello.
enum Facts {
    static let cycles = "Un ciclo è il 100% di batteria consumato, anche a pezzi (due volte il 50%). I MacBook recenti sono progettati per tenere fino all'80% della capacità a 1000 cicli. Il tuo numero lo vedi tenendo premuto Opzione sul menu Apple, poi Informazioni di sistema, Alimentazione."
    static let plugged = "Puoi tenerlo attaccato: il Mac gestisce la carica da solo. Stare sempre al 100% però invecchia di più la batteria, quindi conviene il limite di carica (80 o 90%) in Impostazioni di Sistema, Batteria, Ricarica."
    static let limit = "80% è la scelta più protettiva, 90% è un buon compromesso per tutti i giorni, 100% quando ti serve tutta l'autonomia. Ogni tanto il Mac arriva comunque al 100% per tenere precisa la stima."
    static let empty = "Non serve scaricarla del tutto, e lasciarla a zero a lungo può danneggiarla. Ricaricala quando ti è comodo, meglio se prima del 20%."
    static let heat = "Il MacBook lavora bene tra 10 e 35 °C. Il calore forte rovina la batteria in modo permanente: non lasciarlo al sole o in auto e non coprire le prese d'aria, soprattutto in carica."
    static let storage = "Se non lo usi per molto, spegnilo con la batteria intorno al 50% e tienilo al fresco. Oltre sei mesi, riportalo al 50% ogni sei mesi."
    static let charger = "Con un caricatore meno potente del suo si carica più lentamente, e sotto sforzo può non bastare. Usa un alimentatore e un cavo USB-C affidabili."

    private static let topics: [(pattern: String, answer: String)] = [
        ("\\bcicl", cycles),
        ("(sempre|notte|tutto il giorno).*(attaccat|collegat|in carica|corrente)|(attaccat|collegat|in carica).*(sempre|notte|tutto il giorno|fa male|rovina)", plugged),
        ("(80|90|100)\\s?%?.*(limite|meglio|caric)|(limite|meglio|quanto).*(80|90|100)|limite di carica", limit),
        ("(scaric\\w*).*(del tutto|completamente|a zero|fino a 0)|calibr|(arrivare|arrivo) a (zero|0)", empty),
        ("temperatur|al sole|in auto|freddo|caldo estremo", heat),
        ("non (lo )?us(o|erò).*(mes|settiman|tempo)|conserv|metterlo via|inutilizzat", storage),
        ("caricator|alimentator|caricabatter", charger),
    ]

    static func answer(for question: String) -> String? {
        let q = question.lowercased()
        return topics.first { q.range(of: $0.pattern, options: .regularExpression) != nil }?.answer
    }

    /// "Perché si scarica in fretta / si scalda?": qui contano i dati veri del Mac.
    static func isAboutDrain(_ question: String) -> Bool {
        question.lowercased().range(
            of: "(scarica|consuma|dura)\\w*.*(fretta|veloc|subito|tanto|poco|troppo)|scald|bollente|\\bvent(ola|ole)\\b",
            options: .regularExpression) != nil
    }
}
