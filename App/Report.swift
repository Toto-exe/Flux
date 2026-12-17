import SwiftUI
import Darwin

/// Raccoglie i dati del resoconto, al massimo ogni 30 secondi.
final class Report: ObservableObject {
    static let shared = Report()
    @Published private(set) var data: ReportData

    private var energy: [pid_t: UInt64] = [:]     // energia già usata da ogni processo
    private var names: [pid_t: String] = [:]
    private var watts: [String: Double] = [:]     // consumo recente di ogni app
    private var gone: [String: Date] = [:]        // app chiuse da Flux e quando
    private var lastTick: Date?
    private var wasPlugged = true
    private var lastSave = Date.distantPast

    private static var file: URL { Plan.folder.appendingPathComponent("resoconto.json") }

    private init() {
        data = (try? Data(contentsOf: Self.file)).flatMap { try? JSONDecoder().decode(ReportData.self, from: $0) }
            ?? ReportData()
    }

    func save() {
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(data).write(to: Self.file, options: .atomic)
    }

    /// Flux ha appena chiuso un'app: da ora conto quello che non consuma più.
    func closed(_ pid: pid_t) {
        guard let name = names[pid], name != "Processi di sistema" else { return }
        gone[name] = .now
    }

    func sample(_ info: BatteryInfo, now: Date = .now) {
        data.add(level: info.level, plugged: info.plugged, at: now)
        if let lastTick, now.timeIntervalSince(lastTick) < 30 { return }
        let dt = lastTick.map { now.timeIntervalSince($0) } ?? 0
        lastTick = now
        let onBattery = !info.plugged && !wasPlugged
        wasPlugged = info.plugged

        var used: [String: Double] = [:]
        var seenEnergy: [pid_t: UInt64] = [:]
        var seenNames: [pid_t: String] = [:]
        for pid in Self.pids() {
            guard let total = Self.energy(pid), let name = Self.appName(pid) else { continue }
            seenEnergy[pid] = total
            seenNames[pid] = name
            guard !energy.isEmpty else { continue }
            let before = names[pid] == name ? energy[pid] ?? 0 : 0
            if total >= before { used[name, default: 0] += Double(total - before) / 1e9 }
        }
        energy = seenEnergy
        names = seenNames
        // Dopo uno stop non so dove attribuire il consumo: riparto da qui.
        guard dt > 0, dt <= 180 else { return }

        for (name, joules) in used {
            watts[name] = (watts[name] ?? joules / dt) * 0.8 + joules / dt * 0.2
            if onBattery, joules > 0.001 { data.apps[name, default: 0] += joules }
        }
        let running = Set(seenNames.values)
        for (name, when) in gone {
            let age = now.timeIntervalSince(when)
            // Riaperta, o passate due ore: smetto di contarla.
            if age > 7200 || (age > 60 && running.contains(name)) { gone[name] = nil; continue }
            guard !running.contains(name) else { continue }
            if !data.closed.contains(name) { data.closed.append(name) }
            if onBattery { data.saved += (watts[name] ?? 0) * dt }
        }
        if now.timeIntervalSince(lastSave) > 300 { lastSave = now; save() }
    }

    private static func pids() -> [pid_t] {
        var list = [pid_t](repeating: 0, count: 4096)
        let count = proc_listallpids(&list, Int32(list.count * MemoryLayout<pid_t>.size))
        return count > 0 ? Array(list.prefix(Int(count))) : []
    }

    /// Nanojoule usati dal processore per questo processo (solo i miei processi).
    private static func energy(_ pid: pid_t) -> UInt64? {
        var info = rusage_info_v6()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V6, $0) }
        }
        return result == 0 ? info.ri_energy_nj : nil
    }

    /// L'app a cui appartiene il processo: la cartella .app più esterna.
    private static func appName(_ pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 4096)
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        let path = String(cString: buffer)
        guard let end = path.range(of: ".app/") else { return "Processi di sistema" }
        return URL(fileURLWithPath: String(path[..<end.lowerBound])).lastPathComponent
    }
}

struct ReportPage: View {
    @ObservedObject private var report = Report.shared

    var body: some View {
        ScrollView {
            ReportContent(data: report.data, drainPerHour: Usage.average ?? 10)
                .padding(20)
        }
    }
}
