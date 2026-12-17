import FoundationModels

/// L'AI del Mac, una volta l'ora: tra le app ferme decide quali chiudere.
/// Oltre a qui lavora solo nella chat.
enum Judge {
    struct App {
        let name: String
        /// Minuti dall'ultima volta che l'ho usata.
        let idle: Int
        /// Minuti di uso in tutto, da quando Flux tiene il conto.
        let used: Int
        let cpu: Int
    }

    @Generable
    struct Choice {
        @Guide(description: "Numero dell'app nell'elenco")
        var number: Int
        @Guide(.anyOf(["lascia", "chiudi"]))
        var action: String
    }

    @Generable
    struct Decision {
        var choices: [Choice]
    }

    /// Le posizioni delle app da chiudere; nil se l'AI non è disponibile o non risponde.
    static func close(_ apps: [App]) async -> Set<Int>? {
        guard !apps.isEmpty, SystemLanguageModel.default.isAvailable else { return nil }
        let session = LanguageModelSession(instructions: """
        Risparmi la batteria di un MacBook. Le app dell'elenco sono aperte ma ferme da almeno un'ora. \
        Per ognuna scegli:
        "chiudi" se l'utente la usa poco, o è ferma da molte ore, o consuma CPU senza essere usata;
        "lascia" se l'utente la usa moltissimo e probabilmente ci torna presto.
        """)
        let list = apps.enumerated().map {
            "\($0.offset + 1). \($0.element.name): ferma da \($0.element.idle) minuti, "
                + "usata in tutto \($0.element.used) minuti, CPU \($0.element.cpu)%"
        }.joined(separator: "\n")
        guard let result = try? await session.respond(to: "App:\n\(list)", generating: Decision.self,
                                                      options: GenerationOptions(temperature: 0.1)) else { return nil }
        return Set(result.content.choices.filter { $0.action == "chiudi" }.map { $0.number - 1 }
            .filter { apps.indices.contains($0) })
    }
}
