import AppKit
import CoreServices

/// Il controllo a fondo: chi è acceso, quanto lavora e quando l'ho usato l'ultima volta.
enum Diagnosis {
    struct Item {
        let pid: pid_t
        let name: String
        let id: String
        let cpu: Int
        let menuBar: Bool
        let last: Date?
    }

    /// Servono a tastiera, ventole, finestre e sincronizzazione: non li propongo mai.
    private static let essential = ["karabiner", "macsfancontrol", "crystalidea", "alt-tab", "google.drivefs",
                                    "dropbox", "onedrive", "batteriasana", "anthropic",
                                    "finetune", "eu.exelban.stats"]

    static func items() -> [Item] {
        let task = Process(), pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: "/bin/ps")
        task.arguments = ["-Axo", "pcpu=,comm="]
        task.environment = ["LC_ALL": "C"]
        task.standardOutput = pipe
        do { try task.run() } catch { return [] }
        let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        task.waitUntilExit()
        let lines: [(cpu: Double, path: String)] = text.split(separator: "\n").compactMap { line in
            let parts = line.trimmingCharacters(in: .whitespaces).split(separator: " ", maxSplits: 1)
            guard parts.count == 2, let cpu = Double(parts[0]) else { return nil }
            return (cpu, String(parts[1]).trimmingCharacters(in: .whitespaces))
        }
        let home = NSHomeDirectory() + "/Applications/"
        return NSWorkspace.shared.runningApplications.compactMap { app -> Item? in
            guard let url = app.bundleURL, let id = app.bundleIdentifier, let name = app.localizedName,
                  url.path.hasPrefix("/Applications/") || url.path.hasPrefix(home),
                  !url.path.contains("/Contents/"), !url.path.hasSuffix(".appex"),
                  !essential.contains(where: { id.lowercased().contains($0) }),
                  !Cleaner.shared.kept(id) else { return nil }
            let cpu = lines.filter { $0.path.hasPrefix(url.path + "/") }.reduce(0) { $0 + $1.cpu }
            let opened = MDItemCreateWithURL(nil, url as CFURL)
                .flatMap { MDItemCopyAttribute($0, kMDItemLastUsedDate) as? Date }
            let last = [opened, Memory.all[id]?.last].compactMap { $0 }.max()
            return Item(pid: app.processIdentifier, name: name, id: id, cpu: Int(cpu.rounded()),
                        menuBar: app.activationPolicy != .regular, last: last)
        }
        .sorted { $0.cpu > $1.cpu }
    }

    static func when(_ date: Date?) -> String {
        guard let date else { return "mai visto" }
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: date),
                                                   to: Calendar.current.startOfDay(for: .now)).day ?? 0
        if days <= 0 { return "oggi" }
        return days == 1 ? "ieri" : "\(days) giorni fa"
    }

    static func text(_ items: [Item]) -> String {
        guard !items.isEmpty else { return "Non vedo app aperte oltre a quelle di sistema." }
        var text = "App accese (CPU adesso, ultima volta):\n" + items.prefix(8).map {
            "• \($0.name): \($0.cpu)%, \(when($0.last))"
        }.joined(separator: "\n")
        if items.contains(where: \.menuBar) {
            text += "\nQuelle della barra in alto le usi ancora? Se no, chiudile qui sotto: me lo ricordo."
        }
        return text
    }
}
