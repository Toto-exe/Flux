import SwiftUI
import UserNotifications
import IOKit.pwr_mgt

/// Chiude le app quando non vengono usate da ore.
/// Guarda solo quale app è in primo piano; non salva né invia nulla.
final class Cleaner: ObservableObject {
    static let shared = Cleaner()
    @Published var enabled = UserDefaults.standard.object(forKey: "chiudi") as? Bool ?? true {
        didSet { UserDefaults.standard.set(enabled, forKey: "chiudi") }
    }
    @Published var hours = UserDefaults.standard.object(forKey: "ore") as? Int ?? 3 {
        didSet { UserDefaults.standard.set(hours, forKey: "ore") }
    }
    /// Scelte dell'utente: identificativo app -> chiudere sì/no.
    @Published var choices = UserDefaults.standard.dictionary(forKey: "scelte") as? [String: Bool] ?? [:] {
        didSet { UserDefaults.standard.set(choices, forKey: "scelte") }
    }
    /// A batteria chiude da sola ciò che consuma, senza aspettare ore.
    @Published var auto = UserDefaults.standard.object(forKey: "autoChiudi") as? Bool ?? true {
        didSet { UserDefaults.standard.set(auto, forKey: "autoChiudi") }
    }
    @Published var lastClosed = ""
    static let games = ["roblox", "steam", "minecraft", "epicgames"]
    /// Queste non si chiudono mai, qualunque cosa succeda.
    static func never(_ id: String) -> Bool {
        ["finetune", "eu.exelban.stats"].contains { id.lowercased().contains($0) }
    }
    private var lastUsed: [pid_t: Date] = [:]
    private var observers: [NSObjectProtocol] = []
    private var sleptAt: Date?
    private var lastTick = Date.now
    private var lastSave = Date.distantPast

    private init() {
        let center = NSWorkspace.shared.notificationCenter
        observers.append(center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) {
            [weak self] _ in self?.sleptAt = .now
        })
        observers.append(center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) {
            [weak self] _ in
            guard let self, let start = self.sleptAt else { return }
            let pause = Date.now.timeIntervalSince(start)
            self.lastUsed = self.lastUsed.mapValues { $0.addingTimeInterval(pause) }
            self.sleptAt = nil
        })
        // La lista si aggiorna quando apro, chiudo o cambio app.
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didActivateApplicationNotification,
                     NSWorkspace.didDeactivateApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                guard let self,
                      let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                if let id = app.bundleIdentifier, app.activationPolicy == .regular {
                    Memory.note(id, name: app.localizedName ?? id)
                }
                self.lastUsed[app.processIdentifier] =
                    name == NSWorkspace.didTerminateApplicationNotification ? nil : .now
                self.objectWillChange.send()
            })
        }
    }

    /// Da quanto non uso l'app.
    func status(_ app: NSRunningApplication) -> String {
        if app.isActive { return "in uso" }
        guard let date = lastUsed[app.processIdentifier] else { return "aperta" }
        let minutes = Int(Date.now.timeIntervalSince(date) / 60)
        if minutes < 1 { return "usata ora" }
        return minutes < 60 ? "ferma da \(minutes) min" : "ferma da \(minutes / 60)h \(minutes % 60)m"
    }

    var apps: [NSRunningApplication] {
        let running = NSWorkspace.shared.runningApplications.filter {
            guard let id = $0.bundleIdentifier else { return false }
            return $0.activationPolicy == .regular && id != "com.apple.finder" && id != Bundle.main.bundleIdentifier
        }
        return running.sorted {
            (lastUsed[$0.processIdentifier] ?? .distantPast) > (lastUsed[$1.processIdentifier] ?? .distantPast)
        }
    }

    /// Di base chiude tutte le app tranne quelle che devono restare attive
    /// (musica, messaggi, chiamate, Claude).
    func closes(_ app: NSRunningApplication) -> Bool {
        guard let id = app.bundleIdentifier else { return false }
        if Self.never(id) { return false }
        if let choice = choices[id] { return choice }
        let keep = ["anthropic", "com.apple.music", "spotify", "podcasts", "com.apple.mail", "mobilesms",
                    "whatsapp", "telegram", "slack", "discord", "zoom", "teams", "facetime",
                    // lavori lunghi in sottofondo: non vanno interrotti
                    "com.apple.terminal", "iterm", "xcode", "finalcut", "logic"]
        return !keep.contains { id.lowercased().contains($0) }
    }

    /// App che stanno impedendo lo stop: riproducono, registrano o scaricano qualcosa.
    func busyApps() -> Set<pid_t> {
        var result: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&result) == kIOReturnSuccess,
              let all = result?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return [] }
        var busy: Set<pid_t> = []
        for (pid, assertions) in all {
            busy.insert(pid.int32Value)
            for a in assertions {
                if let owner = a["AssertionOnBehalfOfPID"] as? Int { busy.insert(pid_t(owner)) }
            }
        }
        return busy
    }

    /// Da quanti secondi non uso l'app.
    func idle(_ app: NSRunningApplication) -> TimeInterval {
        lastUsed[app.processIdentifier].map { Date.now.timeIntervalSince($0) } ?? 0
    }

    func check() {
        objectWillChange.send()   // aggiorna i minuti mostrati
        remember()
        let busy = busyApps()
        for app in apps {
            let pid = app.processIdentifier
            let id = app.bundleIdentifier?.lowercased() ?? ""
            let game = Self.games.contains { id.contains($0) }
            // Se mi riavvio, riparto da quello che ricordo (solo se è dopo l'apertura dell'app).
            if lastUsed[pid] == nil, let memory = app.bundleIdentifier.flatMap({ Memory.all[$0]?.last }),
               let launched = app.launchDate, memory > launched { lastUsed[pid] = memory }
            // La prima volta che vedo un'app la considero appena usata.
            // I giochi tengono sveglio il Mac anche in sottofondo: per loro non conta.
            if app.isActive || lastUsed[pid] == nil || (!game && busy.contains(pid)) { lastUsed[pid] = .now; continue }
            guard enabled, closes(app), !(game && Gaming.on),
                  Date.now.timeIntervalSince(lastUsed[pid]!) > Double(hours) * 3600 else { continue }
            lastUsed[pid] = .now   // se rifiuta di chiudersi, riprovo più tardi
            guard app.terminate() else { continue }
            let name = app.localizedName ?? "App"
            Diary.add("Chiusa \(name): non usata da \(hours) ore")
            closed(name, pid: pid, why: "non usata da \(hours) ore")
        }
    }

    /// Segno il tempo sull'app davanti, ma solo se sto davvero usando il Mac.
    private func remember() {
        let seconds = Int(min(Date.now.timeIntervalSince(lastTick), 90))
        guard seconds >= 20 else { return }
        lastTick = .now
        let quiet = CGEventSource.secondsSinceLastEventType(.combinedSessionState,
                                                            eventType: CGEventType(rawValue: ~0)!)
        if quiet < 300, let app = NSWorkspace.shared.frontmostApplication, app.activationPolicy == .regular,
           let id = app.bundleIdentifier, id != "com.apple.loginwindow" {
            Memory.note(id, name: app.localizedName ?? id, seconds: seconds)
        }
        if Date.now.timeIntervalSince(lastSave) > 300 { lastSave = .now; Memory.save() }
    }

    /// Ricordo cosa ho chiuso e lo dico.
    func closed(_ name: String, pid: pid_t, why: String) {
        lastClosed = name
        Report.shared.closed(pid)
        guard Prefs.bool("notifiche", true) else { return }
        let content = UNMutableNotificationContent()
        content.title = "Ho chiuso \(name)"
        content.body = why.prefix(1).uppercased() + why.dropFirst() + ". Così la batteria dura di più."
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "chiusa-\(pid)", content: content, trigger: nil))
    }
}
