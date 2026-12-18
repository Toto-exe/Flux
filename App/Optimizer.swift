import AppKit

/// Lavora sempre in sottofondo, a batteria o con "Esco", senza chiedere niente:
/// chiude le app ferme dopo il tempo scelto dall'utente e, prima di allora, rallenta quelle che lavorano.
/// Controlla anche i processi di macOS rimasti bloccati al massimo.
/// Una volta l'ora l'AI del Mac guarda le app che non uso (`review`).
/// Rallentare è reversibile: l'app torna normale appena la riapro o attacco il caricatore.
final class Optimizer {
    static let shared = Optimizer()

    private struct Candidate {
        let app: NSRunningApplication
        let name: String
        let cpu: Int
        let idle: TimeInterval
        let pids: [pid_t]
    }

    private var slowed: [pid_t: [pid_t]] = [:]
    private var lastRun = Date.distantPast
    private var lastReview = Date.now
    private var reviewing = false
    private var stuck = Stuck()
    /// Giochi rimasti accesi senza finestra: da quando.
    private var hiddenSince: [String: Date] = [:]
    private var observer: NSObjectProtocol?
    private var slowedFile: URL { Plan.folder.appendingPathComponent("rallentate.json") }

    private init() {
        // Se l'app si era chiusa di colpo, rimetto normali i processi rallentati.
        if let data = try? Data(contentsOf: slowedFile), let old = try? JSONDecoder().decode([pid_t].self, from: data) {
            old.forEach { Self.slow($0, false) }
            try? FileManager.default.removeItem(at: slowedFile)
        }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
                guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                self?.restore(app.processIdentifier)
        }
    }

    /// Priorità "di sottofondo" di macOS: core a basso consumo.
    private static func slow(_ pid: pid_t, _ on: Bool) {
        setpriority(PRIO_DARWIN_PROCESS, id_t(pid), on ? PRIO_DARWIN_BG : 0)
    }

    private func saveSlowed() {
        try? JSONEncoder().encode(slowed.values.flatMap { $0 }).write(to: slowedFile)
    }

    private func restore(_ pid: pid_t) {
        guard let pids = slowed.removeValue(forKey: pid) else { return }
        pids.forEach { Self.slow($0, false) }
        saveSlowed()
    }

    func restoreAll() {
        Array(slowed.keys).forEach(restore)
    }

    func run() {
        let saving = Strict.on
        guard Prefs.actions, Cleaner.shared.auto, let info = BatteryInfo.read(), !info.plugged || saving else {
            restoreAll()
            return
        }
        // Ogni 3 minuti basta: deve costare meno di quello che fa risparmiare.
        guard Date.now.timeIntervalSince(lastRun) >= 170 else { return }
        lastRun = .now

        let limit = TimeInterval((saving ? Cleaner.shared.outMinutes : Cleaner.shared.minutes) * 60)
        let busy = Cleaner.shared.busyApps()
        let stats = Self.processes()
        closeHiddenGames(stats, after: limit)
        closeUnwantedMenuBar(after: limit)
        tame(stats)

        for app in Cleaner.shared.apps where !app.isActive && Cleaner.shared.closes(app) {
            let pid = app.processIdentifier
            let game = Self.isGame(app.bundleIdentifier)
            guard !(game && Gaming.on), let bundle = app.bundleURL?.path else { continue }
            let own = stats.filter { $0.path.hasPrefix(bundle + "/") }
            // I giochi tengono sveglio il Mac anche in sottofondo: per loro non conta.
            guard game || !busy.contains(pid) else { continue }
            let cpu = Int(own.reduce(0) { $0 + $1.cpu })
            let idle = Cleaner.shared.idle(app)
            let candidate = Candidate(app: app, name: app.localizedName ?? "App", cpu: cpu, idle: idle,
                                      pids: own.map(\.pid))
            if idle >= limit && Cleaner.shared.present && !Cleaner.shared.related(app) {
                restore(pid)
                Cleaner.shared.quit(app, why: "non la usavi da \(Int(idle / 60)) minuti")
            } else if idle >= (saving ? 60 : 120) && cpu >= 5 {
                // Lavora mentre faccio altro: core a basso consumo finché non ci torno.
                slowDown(candidate)
            }
        }
    }

    /// Una volta l'ora l'AI guarda le app ferme da almeno un'ora e decide quali chiudere.
    /// Valgono gli stessi interruttori delle Preferenze e la lista delle app da non chiudere.
    func review() {
        guard Prefs.actions, !reviewing, Date.now.timeIntervalSince(lastReview) >= 3600, let info = BatteryInfo.read() else { return }
        guard !info.plugged || Strict.on ? Cleaner.shared.auto : Cleaner.shared.enabled else { return }
        lastReview = .now
        let apps = unused()
        guard !apps.isEmpty else { return }
        let stats = Self.processes()
        let list = apps.map { app in
            let folder = (app.bundleURL?.path ?? "-") + "/"
            return Judge.App(name: app.localizedName ?? "App",
                             idle: Int(Cleaner.shared.idle(app) / 60),
                             used: (app.bundleIdentifier.flatMap { Memory.all[$0]?.seconds } ?? 0) / 60,
                             cpu: Int(stats.filter { $0.path.hasPrefix(folder) }.reduce(0) { $0 + $1.cpu }))
        }
        reviewing = true
        Task { @MainActor in
            defer { reviewing = false }
            guard let chosen = await Judge.close(list) else { return }
            // Mentre l'AI pensava posso aver riaperto qualcosa: ricontrollo.
            let still = Set(unused().map(\.processIdentifier))
            let closing = chosen.sorted().filter { still.contains(apps[$0].processIdentifier) }
            Diary.add("Controllo orario dell'IA: " + (closing.isEmpty
                ? "nessuna app da chiudere"
                : "da chiudere " + closing.map { list[$0].name }.joined(separator: ", ")))
            for i in closing {
                restore(apps[i].processIdentifier)
                Cleaner.shared.quit(apps[i], why: "scelta dell'IA, non la usavi da \(list[i].idle) minuti")
            }
        }
    }

    /// Le app aperte che non uso da almeno un'ora e che si possono chiudere.
    private func unused() -> [NSRunningApplication] {
        let busy = Cleaner.shared.busyApps()
        return Cleaner.shared.apps.filter { app in
            let game = Self.isGame(app.bundleIdentifier)
            return !app.isActive && Cleaner.shared.present && Cleaner.shared.closes(app)
                && !Cleaner.shared.related(app) && Cleaner.shared.idle(app) >= 3600
                && !(game && Gaming.on) && (game || !busy.contains(app.processIdentifier))
        }
    }

    private func tame(_ stats: [(pid: pid_t, cpu: Double, path: String)]) {
        for action in stuck.check(stats) {
            if action.restart {
                guard kill(action.pid, SIGTERM) == 0 else { continue }
                Diary.add("Riavviato \(action.name): era bloccato al massimo")
            } else {
                guard setpriority(PRIO_DARWIN_PROCESS, id_t(action.pid), PRIO_DARWIN_BG) == 0 else { continue }
                slowed[action.pid] = [action.pid]
                saveSlowed()
                Diary.add("Rallentato \(action.name): lavorava al massimo")
            }
        }
    }

    private static func isGame(_ id: String?) -> Bool {
        let id = id?.lowercased() ?? ""
        return Cleaner.games.contains { id.contains($0) }
    }

    /// Roblox e simili restano accesi anche senza finestra (icona in alto, servizi): li spengo del tutto.
    private func closeHiddenGames(_ stats: [(pid: pid_t, cpu: Double, path: String)], after limit: TimeInterval) {
        guard !Gaming.on else { hiddenSince = [:]; return }
        /// La cartella .app più esterna che contiene il processo.
        func root(_ path: String) -> String? {
            path.range(of: ".app/").map { String(path[..<$0.upperBound]) }
        }
        let running = NSWorkspace.shared.runningApplications
        let visible = Set(running.filter { $0.activationPolicy == .regular }
            .compactMap { $0.bundleURL.map { $0.path + "/" } })
        let games = Dictionary(grouping: stats.filter { process in
            let path = process.path.lowercased()
            return Cleaner.games.contains { path.contains($0) } && root(process.path) != nil
        }, by: { root($0.path)! })

        hiddenSince = hiddenSince.filter { games[$0.key] != nil && !visible.contains($0.key) }
        for (folder, processes) in games where !visible.contains(folder) {
            let apps = running.filter { ($0.bundleURL?.path ?? "").appending("/").hasPrefix(folder) }
            if apps.contains(where: { $0.isActive || !Cleaner.shared.closes($0) }) { continue }
            let since = hiddenSince[folder] ?? apps.compactMap(\.launchDate).max() ?? .now
            hiddenSince[folder] = since
            guard Date.now.timeIntervalSince(since) >= limit else { continue }

            let pids = processes.map(\.pid)
            pids.forEach { kill($0, SIGTERM) }
            // Sono solo servizi senza finestra: se non escono, li forzo.
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                let alive = Set(Self.processes().filter { $0.path.hasPrefix(folder) }.map(\.pid))
                pids.filter { alive.contains($0) }.forEach { kill($0, SIGKILL) }
            }
            hiddenSince[folder] = nil
            let name = URL(fileURLWithPath: folder).deletingPathExtension().lastPathComponent
            Diary.add("Chiusa \(name): era rimasta accesa in sottofondo")
            Cleaner.shared.closed(name, pid: pids.first ?? 0, why: "era rimasta accesa in sottofondo")
        }
    }

    /// App della barra in alto che ho detto di non usare.
    private func closeUnwantedMenuBar(after limit: TimeInterval) {
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy != .regular && !app.isActive {
            guard let id = app.bundleIdentifier, Cleaner.shared.menuClose.contains(id), !Cleaner.shared.kept(id),
                  !Self.isGame(id), Date.now.timeIntervalSince(app.launchDate ?? .now) >= limit else { continue }
            let name = app.localizedName ?? id, pid = app.processIdentifier
            Task { @MainActor in
                let result = await Activity.shared.close(pid, why: "hai detto che non ti serve")
                if result.ok { Cleaner.shared.closed(name, pid: pid, why: "hai detto che non ti serve") }
            }
        }
    }

    private func slowDown(_ c: Candidate) {
        let pid = c.app.processIdentifier
        let new = slowed[pid] == nil
        c.pids.forEach { Self.slow($0, true) }
        slowed[pid] = c.pids
        saveSlowed()
        if new { Diary.add("Rallentata \(c.name) (CPU \(c.cpu)%)") }
    }

    private static func processes() -> [(pid: pid_t, cpu: Double, path: String)] {
        let task = Process(), pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: "/bin/ps")
        task.arguments = ["-Axo", "pid=,pcpu=,comm="]
        task.environment = ["LC_ALL": "C"]
        task.standardOutput = pipe
        do { try task.run() } catch { return [] }
        let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        task.waitUntilExit()
        return text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            guard parts.count == 3, let pid = pid_t(parts[0]), let cpu = Double(parts[1]) else { return nil }
            return (pid, cpu, parts[2].trimmingCharacters(in: .whitespaces))
        }
    }
}
