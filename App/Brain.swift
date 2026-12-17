import Foundation
import FoundationModels

/// Risponde alle domande libere. Prima il modello grande di Apple (cloud privato, se attivato),
/// altrimenti quello piccolo che gira sul Mac, anche senza internet.
@MainActor
enum Brain {
    /// Gli ultimi scambi, per capire le domande che seguono ("e senza uova?").
    private static var history: [(question: String, answer: String, battery: Bool)] = []

    private static let instructions = """
    Sei Flux, un assistente competente e gentile. Rispondi a qualsiasi domanda, su qualsiasi argomento: \
    scuola, lavoro, cucina, computer, consigli. Non dire mai che un argomento non ti riguarda. \
    Rispondi in italiano dando del tu, in modo concreto e diretto, al massimo 5 frasi, senza markdown, \
    senza ripetere frasi già dette. Se ricevi dati del Mac, usali per un consiglio preciso, senza inventare \
    numeri o app. Non dire di aver chiuso o cambiato qualcosa: per farlo l'utente scrive «chiudi Nome», \
    «non chiudere Nome», «esco» o «sto a casa». Meteo, notizie, prezzi e risultati di oggi non puoi saperli.
    """

    private static let knowledge = "Per durare di più contano: schermo, app che lavorano in sottofondo, "
        + "videochiamate, video, giochi, molte schede del browser e il risparmio energetico."

    static func reset() {
        history = []
    }

    static func answer(_ question: String, data: String, cloudData: String? = nil) async -> String? {
        let aboutBattery = question.lowercased().range(
            of: "batteri|caric|autonomia|consum|corrente|aliment|scald|risparmio|energi|limite|impostazion|modalit|chiud|flux|schermo|stacc|uscire|\\besco\\b|\\bapp\\b|dur|ce la faccio|\\bore\\b|arriv|basta",
            options: .regularExpression) != nil
        // Fuori tema non porto con me i discorsi sulla batteria: il modello piccolo ci resta attaccato.
        let past = history.filter { aboutBattery || !$0.battery }.suffix(3)
            .map { "Utente: \($0.question)\nFlux: \($0.answer)" }.joined(separator: "\n")
        let talk = past.isEmpty ? question : "Conversazione finora:\n\(past)\n\nNuova domanda: \(question)"
        func prompt(_ facts: String) -> String {
            aboutBattery ? "Dati di questo Mac adesso: \(facts) \(knowledge)\n\n\(talk)" : talk
        }
        func keep(_ answer: String) -> String {
            history = Array((history + [(question, answer, aboutBattery)]).suffix(6))
            return answer
        }

        if let better = await cloud(prompt(cloudData ?? data)) { return keep(better) }
        guard SystemLanguageModel.default.isAvailable else { return nil }
        // Se non ci sta (memoria piccola) riprovo senza la conversazione.
        for attempt in [prompt(data), aboutBattery ? "Dati: \(data.prefix(900))\n\n\(question)" : question] {
            let session = LanguageModelSession(instructions: instructions)
            if let response = try? await session.respond(to: attempt, options: GenerationOptions(temperature: 0.3)) {
                return keep(response.content.trimmingCharacters(in: .whitespacesAndNewlines)
                    .replacingOccurrences(of: "**", with: ""))
            }
        }
        return nil
    }

    /// Usa il comando `fm` di macOS 27. Funziona solo se l'utente ha accettato le condizioni.
    private static func cloud(_ prompt: String) async -> String? {
        let tool = "/usr/bin/fm"
        guard FileManager.default.isExecutableFile(atPath: tool) else { return nil }
        let arguments = ["respond", "--model", "pcc", "--no-stream", "-i", instructions, "--text", prompt]
        return await withCheckedContinuation { done in
            DispatchQueue.global(qos: .userInitiated).async {
                let task = Process(), pipe = Pipe()
                task.executableURL = URL(fileURLWithPath: tool)
                task.arguments = arguments
                task.standardInput = FileHandle.nullDevice
                task.standardOutput = pipe
                task.standardError = FileHandle.nullDevice
                do { try task.run() } catch { return done.resume(returning: nil) }
                // Senza rete non resto in attesa per sempre.
                DispatchQueue.global().asyncAfter(deadline: .now() + 25) { if task.isRunning { task.terminate() } }
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                task.waitUntilExit()
                let text = String(decoding: data, as: UTF8.self)
                    .replacingOccurrences(of: "\u{1B}\\[[0-9;]*m", with: "", options: .regularExpression)
                    .replacingOccurrences(of: "**", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let ok = task.terminationStatus == 0 && !text.isEmpty && !text.contains("NOT AGREED")
                done.resume(returning: ok ? text : nil)
            }
        }
    }
}
