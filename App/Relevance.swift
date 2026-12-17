import Foundation

/// Regole semplici, senza AI: una cosa c'entra con quello che sto facendo?
enum Relevance {
    /// Sto usando il Mac: tastiera, mouse o trackpad negli ultimi 5 minuti.
    static func present(quiet: TimeInterval) -> Bool { quiet < 300 }

    /// Passaggi tra due app: se ci salto avanti e indietro, lavorano insieme.
    struct Switch { let a: String; let b: String; let date: Date }

    static func together(_ app: String, _ front: String, in switches: [Switch], now: Date = .now) -> Bool {
        switches.filter {
            now.timeIntervalSince($0.date) < 7200 && (($0.a == app && $0.b == front) || ($0.a == front && $0.b == app))
        }.count >= 3
    }

    static func host(_ url: String) -> String {
        let host = URL(string: url)?.host?.lowercased() ?? ""
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    private static let common: Set<String> = ["google", "youtube", "github", "home", "pagina", "page", "nuova", "scheda",
        "come", "della", "delle", "degli", "nella", "sono", "with", "from", "your", "this", "that", "search", "cerca"]

    static func words(_ title: String) -> Set<String> {
        Set(title.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
            .filter { $0.count >= 4 && !common.contains($0) })
    }

    /// Stesso sito o una parola importante in comune con le schede che ho appena usato.
    static func related(url: String, title: String, recent: [(url: String, title: String)]) -> Bool {
        let site = host(url), own = words(title)
        return recent.contains { (!site.isEmpty && host($0.url) == site) || !own.isDisjoint(with: words($0.title)) }
    }

    /// Siti dove chiudere può far perdere lavoro o interrompere qualcosa.
    static func delicate(_ url: String) -> Bool {
        guard url.hasPrefix("http") else { return true }
        let safe = ["docs.google.", "mail.", "meet.", "calendar.", "figma.", "notion.", "office.", "sharepoint.",
                    "teams.", "zoom.", "whatsapp.", "claude.ai", "chatgpt.", "localhost", "banca", "bank", "paypal.", "poste."]
        let site = host(url)
        return safe.contains { site.contains($0) }
            || ["/edit", "/new", "/compose", "checkout", "/cart"].contains { url.lowercased().contains($0) }
    }
}
