import AppKit

/// Chiude le schede del browser ferme che non c'entrano con quello che sto facendo.
/// macOS chiede una volta il permesso di controllare il browser: senza, non tocca nulla.
final class Tabs {
    static let shared = Tabs()

    private struct Tab {
        let window: String
        let active: Bool
        let url: String
        let title: String
    }

    private static let browsers = ["com.apple.Safari": "Safari", "com.google.Chrome": "Google Chrome",
                                   "com.brave.Browser": "Brave Browser", "com.microsoft.edgemac": "Microsoft Edge"]
    private var used: [String: Date] = [:]
    private var recent: [(url: String, title: String, date: Date)] = []
    private var lastRun = Date.distantPast
    private var running = false
    private let queue = DispatchQueue(label: "schede", qos: .utility)

    static var enabled: Bool { UserDefaults.standard.object(forKey: "chiudiSchede") as? Bool ?? true }

    func check() {
        // Leggere le schede costa (lancia AppleScript): spesso solo mentre uso il browser, per sapere quali guardo.
        let browsing = Self.browsers[NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""] != nil
        guard Prefs.actions, Self.enabled, !running, Date.now.timeIntervalSince(lastRun) >= (browsing ? 110 : 290),
              let info = BatteryInfo.read() else { return }
        let onBattery = !info.plugged || Strict.on
        guard onBattery ? Cleaner.shared.auto : Cleaner.shared.enabled else { return }
        let limit: TimeInterval = onBattery ? Double((Strict.on ? Cleaner.shared.outMinutes : Cleaner.shared.minutes) * 60) : Double(Cleaner.shared.hours) * 3600
        // Se non ci sono, non so cosa sto facendo: non chiudo.
        let present = Relevance.present(quiet: CGEventSource.secondsSinceLastEventType(
            .combinedSessionState, eventType: CGEventType(rawValue: ~0)!))
        guard present else { return }
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let busy = Cleaner.shared.busyApps()
        // I browser nella lista «da non chiudere mai» restano intatti, schede comprese.
        let apps = NSWorkspace.shared.runningApplications.compactMap { app -> (String, String, Bool)? in
            guard let id = app.bundleIdentifier, let name = Self.browsers[id], !Cleaner.shared.kept(id) else { return nil }
            return (id, name, busy.contains(app.processIdentifier))
        }
        guard !apps.isEmpty else { return }
        lastRun = .now
        running = true
        queue.async {
            let found = apps.map { ($0, Self.list($0.1)) }
            DispatchQueue.main.async {
                self.handle(found, front: front, limit: limit)
                self.running = false
            }
        }
    }

    private func handle(_ found: [((String, String, Bool), [Tab])], front: String?, limit: TimeInterval) {
        let now = Date.now
        var seen: [String: Date] = [:]
        for ((id, _, _), tabs) in found {
            for tab in tabs {
                let key = id + tab.url
                if tab.active && id == front {
                    used[key] = now
                    recent.removeAll { $0.url == tab.url }
                    recent.append((tab.url, tab.title, now))
                }
                seen[key] = used[key] ?? now   // la prima volta che la vedo conta come appena usata
            }
        }
        used = seen
        recent.removeAll { now.timeIntervalSince($0.date) > 1800 }
        // Il titolo dell'app davanti conta come «quello che sto facendo».
        var context = recent.map { (url: $0.url, title: $0.title) }
        if let name = NSWorkspace.shared.frontmostApplication?.localizedName { context.append(("", name)) }

        for ((id, name, audio), tabs) in found where !audio {   // se suona o è in chiamata, non tocco
            var left = Dictionary(grouping: tabs, by: \.window).mapValues(\.count)
            for tab in tabs where !tab.active && !Relevance.delicate(tab.url) {
                guard let last = used[id + tab.url], now.timeIntervalSince(last) >= limit,
                      left[tab.window, default: 0] > 1,   // mai l'ultima scheda di una finestra
                      !Relevance.related(url: tab.url, title: tab.title, recent: context) else { continue }
                left[tab.window, default: 0] -= 1
                used[id + tab.url] = nil
                queue.async {
                    guard Self.close(name, window: tab.window, url: tab.url) else { return }
                    // Segno l'indirizzo, così si può riaprire.
                    DispatchQueue.main.async { Diary.add("Chiusa scheda «\(tab.title.prefix(40))» \(tab.url)") }
                }
            }
        }
    }

    /// Script per elencare: finestra, attiva, indirizzo, titolo. Le finestre in incognito restano fuori.
    static func listScript(_ name: String) -> String {
        let safari = name == "Safari"
        return """
        set out to ""
        set sep to character id 9
        tell application "\(name)"
            repeat with w in windows
                try
                    \(safari ? "set activeURL to URL of current tab of w" : "if mode of w is \"incognito\" then error\n            set activeURL to URL of active tab of w")
                    repeat with t in tabs of w
                        set u to URL of t
                        set out to out & (id of w) & sep & ((u is activeURL) as integer) & sep & u & sep & (\(safari ? "name" : "title") of t) & linefeed
                    end repeat
                end try
            end repeat
        end tell
        return out
        """
    }

    static func closeScript(_ name: String) -> String {
        let current = name == "Safari" ? "current tab" : "active tab"
        return """
        on run argv
            tell application "\(name)"
                set w to window id ((item 1 of argv) as integer)
                repeat with t in tabs of w
                    if URL of t is (item 2 of argv) and URL of \(current) of w is not (item 2 of argv) then
                        close t
                        return "ok"
                    end if
                end repeat
            end tell
            return "no"
        end run
        """
    }

    private static func list(_ name: String) -> [Tab] {
        osascript([listScript(name)]).split(separator: "\n").compactMap { line in
            let p = line.split(separator: "\t", maxSplits: 3, omittingEmptySubsequences: false).map(String.init)
            return p.count == 4 ? Tab(window: p[0], active: p[1] == "1", url: p[2], title: p[3]) : nil
        }
    }

    private static func close(_ name: String, window: String, url: String) -> Bool {
        osascript([closeScript(name), window, url]).hasPrefix("ok")
    }

    private static func osascript(_ arguments: [String]) -> String {
        let task = Process(), pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        task.arguments = ["-e"] + arguments
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        do { try task.run() } catch { return "" }
        DispatchQueue.global().asyncAfter(deadline: .now() + 60) { if task.isRunning { task.terminate() } }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        return task.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : ""
    }
}
