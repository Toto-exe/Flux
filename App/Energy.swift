import SwiftUI
import WidgetKit

/// Risparmio energia senza toccare la luminosità. Modalità: 0 automatica, 1 risparmio, 2 elevate.
final class Energy: ObservableObject {
    static let shared = Energy()
    private static let rulesPath = "/etc/sudoers.d/batteriasana"

    @Published var enabled = Prefs.bool("energia", true) { didSet { store(enabled, "energia") } }
    @Published var onPower = UserDefaults.standard.object(forKey: "energiaCarica") as? Int ?? 2 {
        didSet { store(onPower, "energiaCarica") }
    }
    @Published var onBattery = UserDefaults.standard.object(forKey: "energiaBatteria") as? Int ?? 0 {
        didSet { store(onBattery, "energiaBatteria") }
    }
    @Published var saveWhenLow = Prefs.bool("energiaRisparmio", true) { didSet { store(saveWhenLow, "energiaRisparmio") } }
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
        guard installed else { return }

        let strict = Strict.on
        let low = saveWhenLow && (BatteryInfo.read()?.level ?? 100) <= 50
        let fast = BatteryInfo.read()?.fast ?? false
        // Controllo solo se qualcosa è cambiato, o ogni 10 minuti.
        let key = "\(strict) \(low) \(enabled) \(onPower) \(onBattery) \(shortScreen) \(napOff) \(fast)"
        guard key != lastKey || Date.now.timeIntervalSince(lastCheck) > 600 else { return }
        lastKey = key
        lastCheck = .now

        var extra: [(String, Int)] = []
        if let value = Self.original("schermo.txt") { extra.append(("displaysleep", shortScreen || strict ? 3 : value)) }
        if let value = Self.original("powernap.txt") { extra.append(("powernap", napOff || strict ? 0 : value)) }
        let normal = ["-c": onPower, "-b": low ? 1 : onBattery]
        let automatic = enabled
        let plugged = onPower

        queue.async {
            var ok = true
            var changed = false
            func apply(_ source: String, _ name: String, _ value: Int) {
                guard Self.current(name)[source] != value else { return }
                changed = true
                ok = Self.run("/usr/bin/sudo", ["-n", "/usr/bin/pmset", source, name, String(value)]).status == 0 && ok
            }
            for (name, value) in extra { apply("-b", name, value) }

            let saved = UserDefaults.standard.dictionary(forKey: "primaDiEsco") as? [String: Int]
            var wanted: [String: Int] = [:]
            if strict {
                if saved == nil { UserDefaults.standard.set(Self.current("powermode"), forKey: "primaDiEsco") }
                wanted = ["-c": 1, "-b": 1]
            } else if automatic {
                wanted = normal
            } else if let saved {
                wanted = saved      // rimetto com'era prima di "Esco"
            }
            // Sotto carica con 60 W o più il risparmio si spegne, anche con "Esco"; staccando ritorna.
            if fast && (wanted["-c"] ?? Self.current("powermode")["-c"]) == 1 {
                wanted["-c"] = automatic && plugged != 1 ? plugged : 0
            }
            for (source, mode) in wanted { apply(source, "powermode", mode) }
            if ok && !strict { UserDefaults.standard.removeObject(forKey: "primaDiEsco") }

            DispatchQueue.main.async {
                self.failed = !ok
                if changed { WidgetCenter.shared.reloadAllTimelines() }
            }
        }
    }

    /// Legge un valore di pmset per alimentatore (-c) e batteria (-b).
    private static func current(_ key: String) -> [String: Int] {
        var result: [String: Int] = [:]
        var source = ""
        for line in run("/usr/bin/pmset", ["-g", "custom"]).output.split(separator: "\n") {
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
                    picker("In carica", $energy.onPower, high: true)
                    picker("A batteria", $energy.onBattery, high: false)
                    Toggle("Risparmio energetico dal 50% in giù", isOn: $energy.saveWhenLow)
                }
                .disabled(!energy.enabled)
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

    private func picker(_ title: String, _ value: Binding<Int>, high: Bool) -> some View {
        Picker(title, selection: value) {
            Text("Automatica").tag(0)
            Text("Risparmio energetico").tag(1)
            if high { Text("Prestazioni elevate").tag(2) }
        }
    }
}
