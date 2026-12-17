import Foundation

/// Processi di macOS che a volte restano bloccati al massimo e scaricano la batteria.
/// Guardo solo questi: tutto il resto di macOS non lo tocco.
struct Stuck {
    /// Si possono spegnere: macOS li riavvia da solo quando servono.
    static let restartable = ["siriactionsd"]            // Comandi Rapidi e Siri
    /// Analisi di foto e file: non le interrompo, le sposto sui core a basso consumo.
    static let deferrable = ["mediaanalysisd", "photoanalysisd", "suggestd", "corespotlightd"]

    static func knows(_ name: String) -> Bool { restartable.contains(name) || deferrable.contains(name) }

    struct Action: Equatable {
        var pid: pid_t
        var name: String
        var restart: Bool
    }

    private var count: [pid_t: Int] = [:]
    private var done: [String: Date] = [:]

    /// Da chiamare ogni 2 minuti circa: agisce solo dopo tre controlli di fila al massimo (4 minuti o più),
    /// e sullo stesso processo al massimo una volta l'ora.
    mutating func check(_ processes: [(pid: pid_t, cpu: Double, path: String)], now: Date = .now) -> [Action] {
        var seen: [pid_t: Int] = [:]
        var result: [Action] = []
        for process in processes where process.cpu >= 60 {
            // Solo i programmi di sistema veri, non un file qualsiasi con lo stesso nome.
            guard process.path.hasPrefix("/System/") || process.path.hasPrefix("/usr/libexec/") else { continue }
            let name = URL(fileURLWithPath: process.path).lastPathComponent
            guard Self.knows(name) else { continue }
            seen[process.pid] = (count[process.pid] ?? 0) + 1
            guard seen[process.pid]! >= 3, now.timeIntervalSince(done[name] ?? .distantPast) >= 3600 else { continue }
            done[name] = now
            seen[process.pid] = 0
            result.append(Action(pid: process.pid, name: name, restart: Self.restartable.contains(name)))
        }
        count = seen
        return result
    }
}
