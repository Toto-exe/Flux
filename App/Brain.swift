import Foundation
import FoundationModels

/// Risponde alle domande libere. Prima il modello grande di Apple (cloud privato, se attivato),
/// altrimenti quello piccolo che gira sul Mac, anche senza internet.
@MainActor
enum Brain {
    private static var session: LanguageModelSession?
    private static var turns = 0

    /// Volutamente senza batteria: altrimenti il modello si rifiuta di parlare d'altro.
    private static let instructions = """
    Sei un assistente gentile e competente che risponde a qualsiasi domanda: Mac, scuola, lavoro, \
    cucina, calcoli, consigli di ogni giorno. Rispondi in italiano dando del tu, in modo concreto, \
    al massimo 5 frasi, senza markdown. Rispondi subito alla domanda, senza premesse. \
    La cultura generale la conosci: rispondi. Solo meteo, notizie, prezzi e risultati di questi \
    giorni non puoi saperli. Se non sei sicuro di un dettaglio, dillo.
    """

    static func reset() {
        session = nil
        turns = 0
        try? FileManager.default.removeItem(at: transcript)
    }

    /// La conversazione col modello grande, per capire le domande che seguono ("e senza uova?").
    private static var transcript: URL { Plan.folder.appendingPathComponent("conversazione.json") }

    static func answer(_ question: String, data: String) async -> String? {
        // Solo alle domande sul Mac e la batteria aggiungo dati e fatti controllati.
        let aboutBattery = question.lowercased().range(
            of: "batteri|caric|autonomia|consum|corrente|aliment|scald|risparmio|energi|limite|impostazion|modalit|chiud|flux|schermo|stacc|uscire|\\besco\\b",
            options: .regularExpression) != nil
        let prompt = aboutBattery ? """
        Fatti veri: \(Facts.plugged) \(Facts.empty) \(Facts.heat)
        Impostazioni dell'utente e dati di questo Mac adesso: \(data)
        Usa fatti e dati solo se servono, senza inventare numeri. Riporta le impostazioni come sono, senza giudicarle.
        Domanda: \(question)
        """ : question

        // La memoria del modello è piccola: dopo qualche domanda ricomincio.
        if turns >= 6 { reset() }
        if let better = await cloud(prompt) {
            turns += 1
            return better
        }
        guard SystemLanguageModel.default.isAvailable else { return nil }
        for _ in 0..<2 {
            // Le domande sul Mac partono pulite, con le impostazioni di adesso, e non sporcano il resto.
            let current = aboutBattery ? LanguageModelSession(instructions: instructions)
                                       : session ?? LanguageModelSession(instructions: instructions)
            if !aboutBattery { session = current }
            do {
                let response = try await current.respond(to: prompt, options: GenerationOptions(temperature: 0.2))
                turns += 1
                return response.content.trimmingCharacters(in: .whitespacesAndNewlines)
                    .replacingOccurrences(of: "**", with: "")
            } catch {
                reset()
            }
        }
        return nil
    }

    /// Usa il comando `fm` di macOS 27. Funziona solo se l'utente ha accettato le condizioni.
    private static func cloud(_ prompt: String) async -> String? {
        let tool = "/usr/bin/fm"
        guard FileManager.default.isExecutableFile(atPath: tool) else { return nil }
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        let file = transcript.path
        var arguments = ["respond", "--model", "pcc", "--no-stream", "-i", instructions,
                         "--text", prompt, "--save-transcript", file]
        if turns > 0 && FileManager.default.fileExists(atPath: file) { arguments += ["--resume", file] }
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
