import FoundationModels

/// L'AI del Mac decide cosa fare con le app in sottofondo. Gira in un processo di sistema:
/// l'app resta leggera, e la chiamo solo quando c'è qualcosa da decidere.
enum Judge {
    @Generable
    struct Choice {
        @Guide(description: "Numero dell'app nell'elenco")
        var number: Int
        @Guide(.anyOf(["lascia", "rallenta"]))
        var action: String
    }

    @Generable
    struct Decision {
        var choices: [Choice]
    }

    static func decide(level: Int, saving: Bool, apps: [String]) async -> [Int: String]? {
        guard SystemLanguageModel.default.isAvailable else { return nil }
        let session = LanguageModelSession(instructions: """
        Ottimizzi la batteria di un MacBook. Per ogni app in sottofondo scegli un'azione:
        "lascia" se consuma poco o l'utente l'ha appena usata;
        "rallenta" se lavora in sottofondo mentre l'utente fa altro.
        Con batteria bassa o risparmio forte sii più deciso.
        """)
        let list = apps.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        let prompt = "Batteria \(level)%. Risparmio forte: \(saving ? "sì" : "no").\nApp:\n\(list)"
        guard let result = try? await session.respond(to: prompt, generating: Decision.self,
                                                      options: GenerationOptions(temperature: 0.1)) else { return nil }
        return Dictionary(result.content.choices.map { ($0.number - 1, $0.action) }, uniquingKeysWith: { a, _ in a })
    }
}
