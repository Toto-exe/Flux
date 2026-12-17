import AppKit
import UniformTypeIdentifiers

/// Le app che l'utente non vuole far chiudere: le sceglie lui, aperte o no.
enum KeepList {
    /// Proposte della prima volta (solo quelle installate). Poi decide l'utente.
    static let suggested = [
        "com.apple.Music", "com.spotify.client", "com.apple.podcasts", "com.apple.mail", "com.apple.MobileSMS",
        "net.whatsapp.WhatsApp", "ru.keepcoder.Telegram", "com.tdesktop.Telegram", "com.tinyspeck.slackmacgap",
        "com.hnc.Discord", "us.zoom.xos", "com.microsoft.teams2", "com.apple.FaceTime",
        "com.anthropic.claudefordesktop",
        "com.apple.Terminal", "com.googlecode.iterm2", "com.apple.dt.Xcode", "com.apple.FinalCut", "com.apple.logic10",
        "com.finetuneapp.FineTune", "eu.exelban.Stats",
    ]

    /// Lista di partenza. `old` sono le vecchie scelte: identificativo -> chiudere sì/no.
    static func first(old: [String: Bool], installed: (String) -> Bool) -> [String] {
        let kept = suggested.filter { old[$0] != true && installed($0) }
        let chosen = old.filter { !$0.value }.keys.sorted()
        return kept + chosen.filter { !kept.contains($0) }
    }

    static func contains(_ list: [String], _ id: String) -> Bool {
        list.contains { $0.caseInsensitiveCompare(id) == .orderedSame }
    }

    static func url(_ id: String) -> URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) }

    static func name(_ id: String) -> String {
        guard let url = url(id) else { return id }
        let name = FileManager.default.displayName(atPath: url.path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    static func icon(_ id: String) -> NSImage? { url(id).map { NSWorkspace.shared.icon(forFile: $0.path) } }

    /// La finestra di macOS per scegliere le app da aggiungere.
    static func pick() -> [URL] {
        let panel = NSOpenPanel()
        panel.title = "App da non chiudere mai"
        panel.prompt = "Aggiungi"
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        NSApp.activate(ignoringOtherApps: true)
        return panel.runModal() == .OK ? panel.urls : []
    }
}
