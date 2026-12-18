import SwiftUI
import WidgetKit

/// Risparmio energia senza toccare la luminosità. Modalità: 0 automatica, 1 risparmio, 2 elevate.
final class Energy: ObservableObject {
    static let shared = Energy()
    private static let rulesPath = "/etc/sudoers.d/batteriasana"

    @Published var enabled = Prefs.bool("energia", true) { didSet { store(enabled, "energia") } }
    @Published var onBattery = UserDefaults.standard.object(forKey: "energiaBatteria") as? Int ?? 0 {
        didSet { store(onBattery, "energiaBatteria") }
    }
    @Published var saveWhenLow = Prefs.bool("energiaRisparmio", true) { didSet { store(saveWhenLow, "energiaRisparmio") } }
    /// Con Gioco acceso e batteria sopra la soglia, il risparmio energetico si toglie.
    @Published var gameFree = Prefs.bool("giocoLibero", true) { didSet { store(gameFree, "giocoLibero") } }
    @Published var gameLevel = UserDefaults.standard.object(forKey: "giocoSoglia") as? Int ?? 30 {
        didSet { store(gameLevel, "giocoSoglia") }
    }
    @Published var shortScreen = Prefs.bool("schermo", true) { didSet { store(shortScreen, "schermo") } }
    @Published var napOff = Prefs.bool("powernap", true) { didSet { store(napOff, "powernap") } }
    @Published var failed = false
    @Published var authorizing = false
    /// Vero quando il permesso è installato.
    @Published var allowed = FileManager.default.fileExists(atPath: "/etc/sudoers.d/batteriasana")

    private let queue = DispatchQueue(label: "energia")
    private var lastKey = ""
    private var lastCheck = Date.distantPast

    private func store(_ value: Any, _ key: String) {
        UserDefaults.standard.set(value, forKey: key)
        update()
    }

    /// Valore di partenza, per poterlo rimettere.
    private static func original(_ name: String) -> Int? {
        (try? String(contentsOf: Plan.folder.appendingPathComponent(name), encoding: .utf8))
            .flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    /// Mostra la finestra password di macOS e installa il permesso. Parte solo dal pulsante Attiva.
    func authorize() {
        guard !authorizing else { return }
        let screen = Self.original("schermo.txt") ?? Self.current("displaysleep")["-b"]
        let nap = Self.original("powernap.txt") ?? Self.current("powernap")["-b"]
        guard let script = EnergySetup.script(user: NSUserName(), screen: screen, nap: nap) else { failed = true; return }
        authorizing = true
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        task.arguments = [
            "-e", "on run argv",
            "-e", "do shell script (item 1 of argv) with prompt \"Flux: permesso per cambiare la modalità energia.\" with administrator privileges",
            "-e", "end run", script]
        task.standardOutput = FileHandle.nullDevice
        task.terminationHandler = { [weak self] t in
            DispatchQueue.main.async {
                guard let self else { return }
                self.authorizing = false
                guard t.terminationStatus == 0 else { return }     // annullato
                try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
                for (name, value) in [("schermo.txt", screen), ("powernap.txt", nap)] {
                    if let value {
                        try? String(value).write(to: Plan.folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
                    }
                }
                self.allowed = true
                self.lastKey = ""
                Monitor.shared.refresh()
            }
        }
        do { try task.run() } catch { authorizing = false; failed = true }
    }

    func update() {
        let installed = FileManager.default.fileExists(atPath: Self.rulesPath)
        if installed != allowed { allowed = installed }
        guard installed, Prefs.actions else { return }

        let strict = Strict.on
        let info = BatteryInfo.read()
        let level = info?.level ?? 100
        let low = saveWhenLow && level <= 50
        let gameOn = gameFree && Gaming.on && level > gameLevel
        var charging = BatteryInfo.chargingMode(watts: info?.chargeWatts, level: level, strict: strict,
                                                home: Plan.load()?.kind == .home, gaming: Gaming.on)
        if charging == 2 && !Self.hasHighPower { charging = 0 }      // non tutti i Mac l'hanno
        // Controllo solo se qualcosa è cambiato, o ogni 10 minuti.
        let key = "\(strict) \(low) \(enabled) \(gameOn) \(charging) \(onBattery) \(shortScreen) \(napOff)"
        guard key != lastKey || Date.now.timeIntervalSince(lastCheck) > 600 else { return }
        lastKey = key
        lastCheck = .now

        var extra: [(String, Int)] = []
        if let value = Self.original("schermo.txt") { extra.append(("displaysleep", shortScreen || strict ? 3 : value)) }
        if let value = Self.original("powernap.txt") { extra.append(("powernap", napOff || strict ? 0 : value)) }
        let normal = ["-c": charging, "-b": low ? 1 : onBattery]
        let automatic = enabled

        queue.async {
            var ok = true
            var changed = false
            let table = Self.table()       // una sola lettura di pmset per giro
            func apply(_ source: String, _ name: String, _ value: Int) {
                guard Self.current(name, in: table)[source] != value else { return }
                changed = true
                ok = Self.run("/usr/bin/sudo", ["-n", "/usr/bin/pmset", source, name, String(value)]).status == 0 && ok
            }
            for (name, value) in extra { apply("-b", name, value) }

            let saved = UserDefaults.standard.dictionary(forKey: "primaDiEsco") as? [String: Int]
            var wanted: [String: Int] = [:]
            if strict {
                if saved == nil { UserDefaults.standard.set(Self.current("powermode", in: table), forKey: "primaDiEsco") }
                wanted = ["-c": charging, "-b": 1]      // in carica decide l'alimentatore
            } else if automatic {
                wanted = normal
            } else if let saved {
                wanted = saved      // rimetto com'era prima di "Esco"
            }
            if gameOn, wanted["-b"] == 1 { wanted["-b"] = 0 }       // gioco sopra la soglia: niente risparmio
            for (source, mode) in wanted { apply(source, "powermode", mode) }
            if ok && !strict { UserDefaults.standard.removeObject(forKey: "primaDiEsco") }

            DispatchQueue.main.async {
                self.failed = !ok
                if changed { WidgetCenter.shared.reloadAllTimelines() }
            }
        }
    }

    /// Legge un valore di pmset per alimentatore (-c) e batteria (-b).
    /// Prestazioni elevate esistono solo su alcuni Mac (non sui chip base): lo dice pmset.
    static let hasHighPower: Bool = run("/usr/bin/pmset", ["-g", "cap"]).output.contains("highpowermode")

    private static func table() -> String { run("/usr/bin/pmset", ["-g", "custom"]).output }

    private static func current(_ key: String, in table: String? = nil) -> [String: Int] {
        var result: [String: Int] = [:]
        var source = ""
        for line in (table ?? Self.table()).split(separator: "\n") {
            if line.hasPrefix("Battery Power") { source = "-b" }
            if line.hasPrefix("AC Power") { source = "-c" }
            let parts = line.split(separator: " ")
            if parts.count == 2, parts[0] == key { result[source] = Int(parts[1]) }
        }
        return result
    }

    private static func run(_ path: String, _ arguments: [String]) -> (status: Int32, output: String) {
        let task = Process(), pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: path)
        task.arguments = arguments
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        do { try task.run() } catch { return (1, "") }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        return (task.terminationStatus, String(decoding: data, as: UTF8.self))
    }
}

struct EnergySection: View {
    private static var hasHighPower: Bool { Energy.hasHighPower }
    @ObservedObject private var energy = Energy.shared

    var body: some View {
        Section("Risparmio energia") {
            if energy.allowed {
                if Strict.on {
                    LabeledContent("Risparmio di «Esco» acceso") {
                        Button("Togli") {
                            Strict.set(false)
                            if let kind = Plan.load()?.kind, kind == .out || kind == .back { Plan.save(nil) }
                            Monitor.shared.refresh()
                        }
                    }
                }
                Toggle("Cambia modalità in automatico", isOn: $energy.enabled)
                Group {
                    picker("A batteria", $energy.onBattery)
                    Toggle("Risparmio energetico dal 50% in giù", isOn: $energy.saveWhenLow)
                }
                .disabled(!energy.enabled)
                Text(Self.hasHighPower ? "In carica sceglie Flux: prestazioni elevate con Gioco o Casa e alimentatore da 90 W in su, altrimenti automatica. Con la carica lenta, risparmio con Esco o fino al 50%."
                     : "In carica sceglie Flux: automatica, o risparmio con la carica lenta se usi Esco o sei fino al 50%. Questo Mac non ha le prestazioni elevate.")
                    .font(.caption).foregroundStyle(.secondary)
                Toggle("Con Gioco acceso togli il risparmio energetico", isOn: $energy.gameFree)
                if energy.gameFree {
                    Stepper("…se la batteria è sopra il \(energy.gameLevel)%", value: $energy.gameLevel, in: 5...95, step: 5)
                }
                Toggle("A batteria spegni lo schermo dopo 3 minuti di inattività", isOn: $energy.shortScreen)
                Toggle("A batteria ferma Power Nap", isOn: $energy.napOff)
                if energy.failed { Text("Non sono riuscito a cambiare un'impostazione.").foregroundStyle(.orange) }
            } else {
                Text("Per attivare il risparmio serve la password del Mac, una volta sola.")
                    .font(.callout)
                Button(energy.authorizing ? "In attesa della password…" : "Attiva") { energy.authorize() }
                    .buttonStyle(.borderedProminent)
                    .disabled(energy.authorizing)
                Text("Permette solo di cambiare modalità energia, spegnimento schermo e Power Nap.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func picker(_ title: String, _ value: Binding<Int>) -> some View {
        Picker(title, selection: value) {
            Text("Automatica").tag(0)
            Text("Risparmio energetico").tag(1)
        }
    }
}
