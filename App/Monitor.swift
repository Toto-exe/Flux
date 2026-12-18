import SwiftUI
import UserNotifications
import WidgetKit
import ServiceManagement
import IOKit.ps

enum Prefs {
    /// Interruttore generale: spento, Flux non tocca niente sul Mac.
    static var actions: Bool { bool("azioni", true) }

    static func bool(_ key: String, _ fallback: Bool) -> Bool {
        UserDefaults.standard.object(forKey: key) as? Bool ?? fallback
    }
}

final class Monitor: ObservableObject {
    static let shared = Monitor()
    @Published var info = BatteryInfo.read()
    @Published var plan = Plan.load()
    @Published var loginEnabled = SMAppService.mainApp.status == .enabled
    private var timer: Timer?
    private var lastState = ""
    private var lastAlert = ""
    private var watcher: DispatchSourceFileSystemObject?
    private var settingLimit = false
    private var strict = Strict.on
    private var gaming = Gaming.on
    /// Limiti che non sono riuscito a impostare, e quando: riprovo il giorno dopo.
    /// Ogni tentativo sveglia Comandi Rapidi, quindi niente insistenza.
    private var failed = UserDefaults.standard.dictionary(forKey: "limiteFallito") as? [String: Double] ?? [:] {
        didSet { UserDefaults.standard.set(failed, forKey: "limiteFallito") }
    }
    @Published var limit = ChargeLimit.current
    /// 0 = automatico, altrimenti da 80 a 100 (di 5 in 5) scelto a mano.
    @Published var limitChoice = UserDefaults.standard.integer(forKey: "limite") {
        didSet {
            UserDefaults.standard.set(limitChoice, forKey: "limite")
            failed = [:]
            refresh()
        }
    }

    private var samples: [(date: Date, level: Int)] = []
    private var samplesLowPower = false
    private var lastPower = ""
    private var usage = Usage()

    /// Misura il consumo reale a batteria (ultima ora) e l'app in uso.
    private func measure(_ info: BatteryInfo) {
        let now = Date.now
        // Cambiata la modalità energia: il consumo di prima non vale più.
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        if lowPower != samplesLowPower { samples = []; samplesLowPower = lowPower }
        // Se ho dormito o sono in presa, ricomincio.
        if info.plugged || samples.last.map({ now.timeIntervalSince($0.date) > 300 }) == true { samples = [] }
        if !info.plugged { samples.append((now, info.level)) }
        samples.removeAll { now.timeIntervalSince($0.date) > 3600 }
        var drain: Double?
        if let first = samples.first, now.timeIntervalSince(first.date) >= 900, first.level - info.level >= 2 {
            drain = Double(first.level - info.level) / now.timeIntervalSince(first.date) * 3600
        }
        if !info.plugged {
            // Il calo vero conta più della stima di macOS, che salta a ogni picco.
            if let drain { Usage.learn(drain) }
            else if let left = info.minutesLeft, left > 0 { Usage.learn(Double(info.level) / Double(left) * 60) }
        }
        let front = NSWorkspace.shared.frontmostApplication
        let id = front?.bundleIdentifier?.lowercased() ?? ""
        let own = id == Bundle.main.bundleIdentifier
        let heavy = ["roblox", "steam", "minecraft", "epicgames", "finalcut", "premiere", "blender",
                     "resolve", "zoom", "teams", "xcode"].contains { id.contains($0) }
        let new = Usage(drain: drain, app: own ? usage.app : front?.localizedName,
                        heavy: own ? usage.heavy : heavy)
        if new != usage || Usage.load() == nil { usage = new; new.save() }
    }

    /// Apre la chat se il widget l'ha chiesto.
    private func openChatIfAsked() {
        let flag = Plan.folder.appendingPathComponent("apri-chat")
        guard let date = (try? FileManager.default.attributesOfItem(atPath: flag.path))?[.modificationDate] as? Date
        else { return }
        try? FileManager.default.removeItem(at: flag)
        if Date.now.timeIntervalSince(date) < 30 { DispatchQueue.main.async { AppDelegate.ask() } }
    }

    private func openSettingsIfAsked() {
        let flag = Plan.folder.appendingPathComponent("apri-impostazioni")
        guard let date = (try? FileManager.default.attributesOfItem(atPath: flag.path))?[.modificationDate] as? Date
        else { return }
        try? FileManager.default.removeItem(at: flag)
        if Date.now.timeIntervalSince(date) < 30 { DispatchQueue.main.async { MainWindow.show() } }
    }

    var advice: Advice? {
        info.map { Advice.make(level: $0.level, plugged: $0.plugged, plan: plan, gaming: Gaming.on,
                           needsPermission: Strict.on && !Energy.shared.allowed, limit: limit, usage: usage) }
    }

    private init() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.refresh() }
        timer?.tolerance = 15      // macOS raggruppa i risvegli
        watch()
        watchPower()
        refresh()
    }

    /// Stacco, attacco o cambio modalità: aggiorno il widget subito, senza aspettare il timer.
    private func watchPower() {
        let callback: IOPowerSourceCallbackType = { _ in Monitor.shared.powerChanged() }
        if let source = IOPSNotificationCreateRunLoopSource(callback, nil)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        }
        // Se cambio il colore nelle Impostazioni di macOS, il widget lo segue.
        NotificationCenter.default.addObserver(forName: NSColor.systemColorsDidChangeNotification,
                                               object: nil, queue: .main) { _ in
            WidgetCenter.shared.reloadAllTimelines()
            StatusBar.shared.apply()
        }
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange,
                                               object: nil, queue: .main) { [weak self] _ in self?.powerChanged() }
    }

    private func powerChanged() {
        guard let now = BatteryInfo.read() else { return }
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        let power = "\(now.plugged) \(lowPower) \(now.level)"
        guard power != lastPower else { return }
        let switched = !lastPower.hasPrefix("\(now.plugged) \(lowPower) ")
        lastPower = power
        refresh()
        // La stima di macOS arriva dopo un minuto o due: ricontrollo.
        if switched {
            for delay in [45.0, 120.0] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.refresh() }
            }
        }
    }

    /// Reagisce subito quando si tocca un tasto del widget.
    private func watch() {
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        let fd = open(Plan.folder.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in
            self?.openChatIfAsked()
            self?.openSettingsIfAsked()
            Activity.shared.handleCloseRequests()
            guard let self, Plan.load() != self.plan || Strict.on != self.strict || Gaming.on != self.gaming else { return }
            self.refresh()
        }
        source.resume()
        watcher = source
    }

    var wantedLimit: Int { limitChoice == 0 ? ChargeLimit.wanted(for: plan) : limitChoice }

    private func applyLimit() {
        let value = wantedLimit
        guard Prefs.actions, value != limit, !settingLimit,
              Date.now.timeIntervalSince1970 - (failed["\(value)"] ?? 0) > 86400 else { return }
        settingLimit = true
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        task.arguments = ["run", ChargeLimit.shortcutName(value)]
        task.terminationHandler = { [weak self] t in
            DispatchQueue.main.async {
                guard let self else { return }
                self.settingLimit = false
                let ok = t.terminationStatus == 0
                if ok { ChargeLimit.remember(value) }
                self.failed["\(value)"] = ok ? nil : Date.now.timeIntervalSince1970
                self.limit = ok ? value : nil
                if !ok { ChargeLimit.remember(nil) }
                WidgetCenter.shared.reloadAllTimelines()
                if ok { self.refresh() }
            }
        }
        do { try task.run() } catch { settingLimit = false }
    }

    func refresh() {
        info = BatteryInfo.read()
        plan = Plan.load()
        // Ho appena acceso "Esco" e manca il permesso: compare subito la finestra della password.
        let needsPassword = Strict.on && !strict && !Energy.shared.allowed
        strict = Strict.on
        if needsPassword { Energy.shared.authorize() }
        gaming = Gaming.on
        if let info {
            measure(info)
            Report.shared.sample(info)
            Stats.shared.add(level: info.level, plugged: info.plugged)
        }
        openChatIfAsked()
        Activity.shared.handleCloseRequests()
        if let info { Activity.shared.update(plugged: info.plugged) }
        applyLimit()
        Energy.shared.update()
        Cleaner.shared.check()
        Optimizer.shared.run()
        Optimizer.shared.review()
        Tabs.shared.check()
        guard let info, let advice else { return }

        let state = "\(info.level) \(info.plugged) \(info.watts ?? 0) \(ProcessInfo.processInfo.isLowPowerModeEnabled) \(Strict.on) \(Gaming.on) "
            + "\(advice.title) \(Autonomy.minutes(info, usage: usage) / 5)"
        if state != lastState {
            lastState = state
            WidgetCenter.shared.reloadAllTimelines()
        }
        StatusBar.shared.update(level: info.level, advice: advice)
        let alert = advice.notify && Prefs.bool("notifiche", true) ? advice.title : ""
        if !alert.isEmpty && alert != lastAlert {
            let content = UNMutableNotificationContent()
            content.title = "\(advice.title) (\(info.level)%)"
            content.body = advice.detail
            content.sound = .default
            UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: "batteria", content: content, trigger: nil))
        }
        lastAlert = alert
    }

    /// Risponde a una frase scritta dall'utente.
    func say(_ text: String) -> String {
        switch Plan.read(text) {
        case .plan(let p):
            Plan.save(p)
            // "sto a casa e gioco": vale tutte e due.
            if text.lowercased().range(of: "\\bgioc", options: .regularExpression) != nil, p.kind != .game {
                Gaming.set(true)
            }
        case .stopGame:
            Gaming.set(false)
        case .clear:
            Plan.save(nil)
            Gaming.set(false)
            Strict.set(false)
        case .stopSaving:
            Strict.set(false)
            if let kind = Plan.load()?.kind, kind == .out || kind == .back { Plan.save(nil) }
            refresh()
            return "Risparmio di Esco tolto. Torno alle tue impostazioni."
        case .status:
            refresh()
            Activity.shared.measureNow()
            let heavy = Activity.shared.top.map { "\($0.name) (CPU \($0.cpu)%)" }.joined(separator: ", ")
            let who = heavy.isEmpty ? "" : " Adesso pesano di più: \(heavy)."
            guard let info else { return "Batteria non disponibile" }
            let state = info.plugged ? " e collegato alla corrente" : ""
            return "Sei al \(info.level)%\(state). " + Autonomy.sentence(info, usage: usage) + who
        case .needTime: return "A che ora torni? Es. «torno alle 19»"
        case .unknown: return "Non ho capito. Scrivimelo in un altro modo."
        }
        refresh()
        WidgetCenter.shared.reloadAllTimelines()
        var reply = advice.map { "\($0.title). \($0.detail)." } ?? "Batteria non disponibile"
        if Strict.on {
            reply += Energy.shared.allowed
                ? " Risparmio energetico acceso finché non lo togli."
                : " Inserisci la password del Mac nella finestra di macOS: serve solo questa volta."
        }
        return limit == wantedLimit ? reply + " Limite al \(wantedLimit)%." : reply
    }

    func setLogin(_ on: Bool) {
        if on { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
        loginEnabled = SMAppService.mainApp.status == .enabled
    }
}

