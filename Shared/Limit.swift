import Foundation

/// Limite di carica: l'app lo cambia con due comandi rapidi di macOS.
enum ChargeLimit {
    static func shortcutName(_ value: Int) -> String { "Flux \(value)" }

    /// Di norma 90; 100 solo se l'utente sta per uscire.
    static func wanted(for plan: Plan?) -> Int {
        plan?.kind == .out || plan?.kind == .leave ? 100 : 90
    }

    private static var file: URL { Plan.folder.appendingPathComponent("limite.txt") }

    /// Ultimo limite impostato dall'app (nil se non ci è mai riuscita).
    static var current: Int? {
        (try? String(contentsOf: file, encoding: .utf8)).flatMap { Int($0) }
    }

    static func remember(_ value: Int?) {
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        if let value { try? String(value).write(to: file, atomically: true, encoding: .utf8) }
        else { try? FileManager.default.removeItem(at: file) }
    }
}
