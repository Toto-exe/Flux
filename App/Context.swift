import Foundation

/// Quello che la chat sa delle impostazioni. Si rilegge a ogni messaggio, così è sempre aggiornato.
struct ChatContext {
    var limitChoice = 0              // 0 = automatico, altrimenti da 80 a 100 (di 5 in 5)
    var limitWanted = 90             // il limite che Flux vuole adesso
    var limitSet: Int?               // quello che è riuscito davvero a impostare
    var mode = "nessun programma per oggi"
    var gaming = false
    var saving = false               // risparmio di "Esco"
    var energy = ""                  // come gestisce la modalità energia
    var closing = ""                 // chiusura automatica delle app
    var keep: [String] = []          // lista dell'utente: app da non chiudere
    var forecast = ""                // consiglio e stima del momento
    var tips: [String] = []          // cosa è spento e aiuterebbe l'autonomia

    var limitSentence: String {
        let choice = limitChoice == 0 ? "automatico (\(limitWanted)%)" : "\(limitChoice)%"
        if limitSet == limitWanted { return "Il limite di carica è \(limitWanted)%, impostato da Flux (scelta: \(choice))." }
        return "In Flux hai scelto il limite \(choice), ma l'app non riesce ad applicarlo: manca il comando rapido «Flux \(limitWanted)». "
            + "Vale quello delle Impostazioni di macOS, alla voce Batteria, che io non posso leggere."
    }

    private var modeSentence: String {
        "Programma: \(mode)" + (gaming ? ", e stai giocando" : "")
            + (saving ? ". Risparmio di Esco acceso." : ". Risparmio di Esco spento.")
    }

    var keepSentence: String {
        keep.isEmpty ? "La tua lista di app da non chiudere è vuota: le scegli in Preferenze."
                     : "Non chiudo mai: " + keep.joined(separator: ", ") + "."
    }

    /// Tutto insieme, per il modello.
    var text: String {
        [limitSentence, modeSentence, energy, closing, keepSentence, forecast]
            .filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// Domande sulle impostazioni: rispondo con i valori veri, senza passare dal modello.
    func answer(to question: String) -> String? {
        let q = question.lowercased()
        func has(_ pattern: String) -> Bool { q.range(of: pattern, options: .regularExpression) != nil }

        // I consigli sulle impostazioni li do io: il modello piccolo li inventa.
        if has("(conviene|dovrei|consigli|secondo te|posso).*(impostazion|cambi)|impostazion.*(dur|ottimizz|meglio|autonomia)|cosa (posso )?(cambi|impost|attiv).*(dur|batteria|autonomia)") {
            return tips.isEmpty
                ? "Per l'autonomia sei già a posto: non c'è niente da cambiare. Quando esci premi «Esco», che accende il risparmio rigido."
                : "Per farla durare di più: " + tips.joined(separator: "; ") + "."
        }
        if has("(come sto|come va|com'è|com'e').*(risparmio|energi)|risparmio.*(come sto|messo|acceso|attivo)|(è|e') (acceso|attivo) il risparmio") {
            return modeSentence + " " + energy
        }
        if has("impostazion|configurazion|come (sei|è) (impostat|configurat)|cosa ho impostato")
            && has("(che|quali|mie|mia|ho|sono|riepil|dimmi|flux)") && !has("macos|sistema|wi-?fi|bluetooth|conviene|meglio|cambi|secondo te|come (cambio|faccio)") {
            return "Ecco come sono impostato. " + [limitSentence, modeSentence, energy, closing, keepSentence]
                .filter { !$0.isEmpty }.joined(separator: "\n")
        }
        // "80 o 90 è meglio?" resta un consiglio; "che limite ho?" vuole il mio valore.
        if has("limite") && has("(carica|batteria|impostat|messo|metti|mio|\\bho\\b|quant|quale|che limite)|^limite")
            && !has("meglio|conviene|velocit|cors") {
            return (has("^(metti|imposta|cambia)") ? "Il limite si cambia da Impostazioni, Preferenze. " : "") + limitSentence
        }
        if has("perch.*chiud") {
            return "Le app ferme continuano a consumare un po' di energia e di memoria. " + closing + " " + keepSentence
        }
        if has("(quali|che) app.*(non (chiud|tocc)|tieni apert|important)|lista.*(app|chiud)") { return keepSentence }
        if has("(che|quale|in che) modalit|programma (di )?oggi|sono in (casa|esco)") {
            return modeSentence + (forecast.isEmpty ? "" : " " + forecast)
        }
        return nil
    }
}
