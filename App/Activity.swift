import SwiftUI
import UserNotifications
import WidgetKit
import IOKit.pwr_mgt

/// Chi consuma di più e chi impedisce al Mac di andare in stop.
final class Activity: ObservableObject {
    static let shared = Activity()
    @Published var top: [TopApp] = []
    /// Un processo di macOS (non un'app) che sta lavorando tantissimo.
    @Published var hog: TopApp?
    private var hogCount = 0
    private var blockedSince: [pid_t: Date] = [:]
    private var warned: Set<pid_t> = []
    private var heavyCount: [pid_t: Int] = [:]
    private var lastMeasure = Date.distantPast
    private var lastReload = Date.distantPast
    private var lastPlugged: Bool?

    private var apps: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.bundleIdentifier != "com.apple.finder"
                && $0.bundleIdentifier != Bundle.main.bundleIdentifier
        }
    }

    func update(plugged: Bool) {
        checkSleepBlockers(plugged: plugged, running: apps)
        // Misuro ogni 2 minuti a batteria, ogni 10 in carica: meno lavoro per il Mac.
        let interval: TimeInterval = plugged ? 600 : 120
        guard plugged != lastPlugged || Date.now.timeIntervalSince(lastMeasure) >= interval - 20 else { return }
        lastPlugged = plugged
        lastMeasure = .now
        let running = apps
        DispatchQueue.global(qos: .utility).async {
            let result = Self.measure(running)
            DispatchQueue.main.async { self.publish(result, plugged: plugged) }
        }
    }

    /// Misura subito, quando lo chiedo in chat.
    func measureNow() {
        publish(Self.measure(apps), plugged: true)
    }

    private func publish(_ result: (apps: [TopApp], hog: TopApp?), plugged: Bool) {
        let new = result.apps
        if !plugged { warnHog(result.hog) }
        hog = result.hog
        let changed = new.map(\.pid) != top.map(\.pid)
        top = new
        TopApp.save(new)
        if changed && Date.now.timeIntervalSince(lastReload) > 300 {
            lastReload = .now
            WidgetCenter.shared.reloadAllTimelines()
        }
        warnHeavy(plugged: plugged)
    }

    /// Avvisa se un processo di sistema resta al massimo per circa 6 minuti.
    private func warnHog(_ new: TopApp?) {
        hogCount = new != nil && new?.name == hog?.name ? hogCount + 1 : 0
        // Di quelli che so sistemare da solo non avviso.
        guard hogCount == 2, let new, !(Cleaner.shared.auto && Stuck.knows(new.name)),
              Prefs.bool("notifiche", true) else { return }
        let content = UNMutableNotificationContent()
        content.title = "macOS sta consumando molto"
        content.body = "Il processo \(new.name) lavora al massimo. Di solito si ferma da solo; se continua, riavvia il Mac."
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "sistema", content: content, trigger: nil))
    }

    /// A batteria, avvisa se un'app lavora molto per circa 6 minuti di fila.
    private func warnHeavy(plugged: Bool) {
        let heavy = plugged || Gaming.on ? [] : top.filter { $0.cpu >= 50 }
        heavyCount = heavyCount.filter { entry in heavy.contains { $0.pid == entry.key } }
        for app in heavy {
            heavyCount[app.pid, default: 0] += 1
            guard heavyCount[app.pid] == 3, Prefs.bool("notifiche", true) else { continue }
            let content = UNMutableNotificationContent()
            content.title = "\(app.name) sta consumando molto"
            content.body = "Chiudila se non ti serve: la batteria dura di più."
            UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: "pesante-\(app.pid)", content: content, trigger: nil))
        }
    }

    /// Somma la CPU di tutti i processi contenuti in ogni app (anche quelli ausiliari).
    private static func measure(_ running: [NSRunningApplication]) -> (apps: [TopApp], hog: TopApp?) {
        let task = Process(), pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: "/bin/ps")
        task.arguments = ["-Axo", "pcpu=,comm="]
        task.environment = ["LC_ALL": "C"]
        task.standardOutput = pipe
        do { try task.run() } catch { return ([], nil) }
        let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        task.waitUntilExit()

        let lines: [(cpu: Double, path: String)] = text.split(separator: "\n").compactMap { line in
            let parts = line.trimmingCharacters(in: .whitespaces).split(separator: " ", maxSplits: 1)
            guard parts.count == 2, let cpu = Double(parts[0]) else { return nil }
            return (cpu, parts[1].trimmingCharacters(in: .whitespaces))
        }
        let bundles = running.compactMap { $0.bundleURL?.path }
        let skip = ["WindowServer", "kernel_task", "ps", "osascript", "Flux"]
        let system = lines.filter { line in line.cpu >= 60 && !bundles.contains { line.path.hasPrefix($0 + "/") } }
            .map { TopApp(pid: 0, name: URL(fileURLWithPath: $0.path).lastPathComponent, cpu: Int($0.cpu)) }
            .filter { !skip.contains($0.name) }
            .max { $0.cpu < $1.cpu }
        let found = running.compactMap { app -> TopApp? in
            guard let bundle = app.bundleURL?.path, let name = app.localizedName else { return nil }
            let cpu = lines.filter { $0.path.hasPrefix(bundle + "/") }.reduce(0) { $0 + $1.cpu }
            return cpu >= 1 ? TopApp(pid: app.processIdentifier, name: name, cpu: Int(cpu.rounded())) : nil
        }
        .sorted { $0.cpu > $1.cpu }
        .prefix(3).map { $0 }
        return (found, system)
    }

    /// Chiusura gentile (l'app può chiedere di salvare), poi controllo che sia davvero chiusa.
    @MainActor @discardableResult
    func close(_ pid: pid_t, why: String = "l'hai chiesto tu") async -> (ok: Bool, text: String) {
        guard let app = NSRunningApplication(processIdentifier: pid) else {
            forget(pid)
            return report(true, "Era già chiusa.")
        }
        let name = app.localizedName ?? "L'app", id = app.bundleIdentifier ?? ""
        let menuBar = app.activationPolicy != .regular
        if Cleaner.shared.kept(id) { return report(false, "\(name) è nella tua lista: la tengo aperta.") }
        var closed = false
        if app.terminate() { closed = await gone(app, pid) }
        // Alcune app della barra in alto (Ollama) rifiutano l'uscita: lì non ci sono documenti da salvare.
        if !closed && menuBar {
            kill(pid, SIGTERM)
            closed = await gone(app, pid)
        }
        guard closed else { return report(false, "✗ \(name) è ancora aperta: forse chiede di salvare.") }
        // Se chiudo un'app della barra in alto, vuol dire che non mi serve: me lo ricordo.
        if menuBar, !id.isEmpty, !Cleaner.shared.menuClose.contains(id) { Cleaner.shared.menuClose.append(id) }
        Diary.add("Chiusa \(name): \(why)")
        Report.shared.closed(pid)
        forget(pid)
        return report(true, "✓ Ho chiuso \(name).")
    }

    /// Aspetto fino a 5 secondi che il processo sparisca.
    @MainActor
    private func gone(_ app: NSRunningApplication, _ pid: pid_t) async -> Bool {
        for _ in 0..<10 {
            try? await Task.sleep(for: .milliseconds(500))
            if app.isTerminated || kill(pid, 0) != 0 { return true }
        }
        return false
    }

    private func forget(_ pid: pid_t) {
        top.removeAll { $0.pid == pid }
        TopApp.save(top)
    }

    private func report(_ ok: Bool, _ text: String) -> (ok: Bool, text: String) {
        TopApp.saveResult(text)
        WidgetCenter.shared.reloadAllTimelines()
        return (ok, text)
    }

    /// Il ✕ del widget: chiudo e avviso com'è andata.
    private func closeFromWidget(_ pid: pid_t) {
        Task { @MainActor in
            let result = await close(pid)
            guard Prefs.bool("notifiche", true) else { return }
            let content = UNMutableNotificationContent()
            content.title = result.text
            try? await UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: "esito-\(pid)", content: content, trigger: nil))
        }
    }

    func handleCloseRequests() {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: Plan.folder.path)) ?? []
        for name in files where name.hasPrefix("chiudi-") {
            try? FileManager.default.removeItem(at: Plan.folder.appendingPathComponent(name))
            if let pid = pid_t(name.dropFirst(7)) { closeFromWidget(pid) }
        }
    }

    /// Avvisa se a batteria un'app tiene sveglio il Mac da più di 10 minuti.
    private func checkSleepBlockers(plugged: Bool, running: [NSRunningApplication]) {
        var result: Unmanaged<CFDictionary>?
        guard !plugged, Prefs.bool("avvisoStop", true),
              IOPMCopyAssertionsByProcess(&result) == kIOReturnSuccess,
              let all = result?.takeRetainedValue() as? [NSNumber: [[String: Any]]]
        else { blockedSince = [:]; warned = []; return }

        var blocking: Set<pid_t> = []
        for (pid, list) in all {
            for assertion in list {
                let type = assertion["AssertType"] as? String ?? ""
                guard type.contains("Sleep") else { continue }
                blocking.insert((assertion["AssertionOnBehalfOfPID"] as? Int).map { pid_t($0) } ?? pid.int32Value)
            }
        }
        blockedSince = blockedSince.filter { blocking.contains($0.key) }
        warned.formIntersection(blocking)
        for app in running where blocking.contains(app.processIdentifier) {
            let pid = app.processIdentifier
            let since = blockedSince[pid] ?? .now
            blockedSince[pid] = since
            guard Date.now.timeIntervalSince(since) >= 600, !warned.contains(pid),
                  Prefs.bool("notifiche", true) else { continue }
            warned.insert(pid)
            let content = UNMutableNotificationContent()
            content.title = "\(app.localizedName ?? "Un'app") tiene sveglio il Mac"
            content.body = "Sei a batteria: chiudila se non ti serve."
            UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: "stop-\(pid)", content: content, trigger: nil))
        }
    }
}
