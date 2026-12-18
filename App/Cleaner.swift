import SwiftUI
import UserNotifications
import WidgetKit
import IOKit.pwr_mgt

/// Chiude le app quando non vengono usate da un po'.
/// Guarda solo quale app è in primo piano; non invia nulla.
final class Cleaner: ObservableObject {
    static let shared = Cleaner()
    @Published var enabled = UserDefaults.standard.object(forKey: "chiudi") as? Bool ?? true {
        didSet { UserDefaults.standard.set(enabled, forKey: "chiudi") }
    }
    @Published var hours = UserDefaults.standard.object(forKey: "ore") as? Int ?? 3 {
        didSet { UserDefaults.standard.set(hours, forKey: "ore") }
    }
    /// La lista dell'utente: queste app non vengono mai chiuse né rallentate.
    @Published var keep = Cleaner.loadKeep() {
        didSet { UserDefaults.standard.set(keep, forKey: "mai") }
    }
    /// App della barra in alto che l'utente ha chiuso perché non gli servono.
    @Published var menuClose = UserDefaults.standard.stringArray(forKey: "barraChiudi") ?? [] {
        didSet { UserDefaults.standard.set(menuClose, forKey: "barraChiudi") }
    }
    /// Dopo quanti minuti fermi chiudo a batteria, e con "Esco". Li sceglie l'utente.
    @Published var minutes = UserDefaults.standard.object(forKey: "minuti") as? Int ?? 15 {
        didSet { UserDefaults.standard.set(minutes, forKey: "minuti") }
    }
    @Published var outMinutes = UserDefaults.standard.object(forKey: "minutiEsco") as? Int ?? 10 {
        didSet { UserDefaults.standard.set(outMinutes, forKey: "minutiEsco") }
    }
    /// A batteria chiude da sola ciò che consuma, senza aspettare ore.
    @Published var auto = UserDefaults.standard.object(forKey: "autoChiudi") as? Bool ?? true {
        didSet { UserDefaults.standard.set(auto, forKey: "autoChiudi") }
    }
    @Published var lastClosed = ""
    static let games = ["roblox", "steam", "minecraft", "epicgames"]
    /// La prima volta creo la lista, rispettando le scelte fatte prima.
    private static func loadKeep() -> [String] {
        let store = UserDefaults.standard
        if let list = store.stringArray(forKey: "mai") { return list }
        let old = store.dictionary(forKey: "scelte") as? [String: Bool] ?? [:]
        let list = KeepList.first(old: old) { KeepList.url($0) != nil }
        store.set(list, forKey: "mai")
        store.set(old.filter(\.value).keys.sorted(), forKey: "barraChiudi")
        return list
    }

    func kept(_ id: String) -> Bool { KeepList.contains(keep, id) }

    func add(_ urls: [URL]) {
        for url in urls {
            guard let id = Bundle(url: url)?.bundleIdentifier, id != Bundle.main.bundleIdentifier else { continue }
            if !kept(id) { keep.append(id) }
            menuClose.removeAll { $0 == id }
        }
    }

    func remove(_ id: String) { keep.removeAll { $0 == id } }
    private var lastUsed: [pid_t: Date] = [:]
    private var switches: [Relevance.Switch] = []
    private var previous = ""

    /// Sono al Mac e sto facendo qualcosa.
    var present: Bool {
        Relevance.present(quiet: CGEventSource.secondsSinceLastEventType(.combinedSessionState,
                                                                        eventType: CGEventType(rawValue: ~0)!))
    }

    /// L'app lavora insieme a quella davanti.
    func related(_ app: NSRunningApplication) -> Bool {
        guard let id = app.bundleIdentifier,
              let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else { return false }
        return Relevance.together(id, front, in: switches)
    }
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
                    if name == NSWorkspace.didActivateApplicationNotification && id != self.previous {
                        if !self.previous.isEmpty {
                            self.switches = Array((self.switches + [.init(a: self.previous, b: id, date: .now)]).suffix(200))
                        }
                        self.previous = id
                    }
                }
                self.lastUsed[app.processIdentifier] =
                    name == NSWorkspace.didTerminateApplicationNotification ? nil : .now
            })
        }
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

    /// Chiude tutte le app tranne quelle nella lista dell'utente.
    func closes(_ app: NSRunningApplication) -> Bool {
        guard let id = app.bundleIdentifier else { return false }
        return !kept(id)
    }

    /// App che stanno tenendo sveglio il Mac: riproducono, registrano o scaricano qualcosa.
    /// Le attività brevi di sottofondo non contano, altrimenti l'app non risulta mai ferma.
    func busyApps() -> Set<pid_t> {
        var result: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&result) == kIOReturnSuccess,
              let all = result?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return [] }
        var busy: Set<pid_t> = []
        for (pid, assertions) in all {
            for a in assertions {
                guard (a["AssertType"] as? String ?? "").contains("Sleep"),
                      !(a["AssertName"] as? String ?? "").contains("Shared Background Assertion") else { continue }
                busy.insert((a["AssertionOnBehalfOfPID"] as? Int).map { pid_t($0) } ?? pid.int32Value)
            }
        }
        // Spesso è un processo ausiliario a lavorare (audio del browser): vale per tutta la sua app.
        let folders = Set(busy.compactMap(Self.appFolder))
        for app in NSWorkspace.shared.runningApplications {
            if let path = app.bundleURL?.path, folders.contains(path) { busy.insert(app.processIdentifier) }
        }
        return busy
    }

    /// La cartella .app più esterna che contiene il processo.
    private static func appFolder(_ pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 4096)
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        let path = String(cString: buffer)
        return path.range(of: ".app/").map { String(path[..<$0.lowerBound]) + ".app" }
    }

    /// Da quanti secondi non uso l'app.
    func idle(_ app: NSRunningApplication) -> TimeInterval {
        lastUsed[app.processIdentifier].map { Date.now.timeIntervalSince($0) } ?? 0
    }

    func check() {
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
            guard Prefs.actions, enabled, present, closes(app), !related(app), !(game && Gaming.on),
                  Date.now.timeIntervalSince(lastUsed[pid]!) > Double(hours) * 3600 else { continue }
            quit(app, why: "non usata da \(hours) ore")
        }
    }

    /// Chiusura gentile: dico «chiusa» solo dopo aver visto che lo è davvero.
    func quit(_ app: NSRunningApplication, why: String) {
        let pid = app.processIdentifier, name = app.localizedName ?? "App"
        lastUsed[pid] = .now   // se rifiuta di chiudersi (per salvare), riprovo più tardi
        guard app.terminate() else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            guard app.isTerminated || kill(pid, 0) != 0 else { return }
            Diary.add("Chiusa \(name): \(why)")
            self?.closed(name, pid: pid, why: why)
            WidgetCenter.shared.reloadAllTimelines()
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
