import WidgetKit
import SwiftUI
import AppIntents

struct ChoosePlan: AppIntent {
    static var title: LocalizedStringResource = "Dimmi cosa fai"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Scelta") var choice: String
    init() {}
    init(_ kind: Plan.Kind) { choice = kind.rawValue }

    func perform() async throws -> some IntentResult {
        if choice == Plan.Kind.out.rawValue {
            // "Esco" accende e spegne il risparmio rigido: solo un tocco qui lo toglie.
            if Strict.on {
                Strict.set(false)
                if let kind = Plan.load()?.kind, kind == .out || kind == .back { Plan.save(nil) }
            } else {
                Plan.save(Plan.make(.out))
            }
        } else if choice == Plan.Kind.game.rawValue {
            Gaming.set(!Gaming.on)      // si somma a Casa o Esco
        } else if let kind = Plan.Kind(rawValue: choice) {
            // Toccare di nuovo il tasto attivo lo spegne.
            Plan.save(Plan.load()?.kind == kind ? nil : Plan.make(kind))
        }
        return .result()
    }
}

struct CloseApp: AppIntent {
    static var title: LocalizedStringResource = "Chiudi app"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Processo") var pid: Int
    init() {}
    init(_ pid: Int32) { self.pid = Int(pid) }

    func perform() async throws -> some IntentResult {
        TopApp.requestClose(Int32(pid))
        return .result()
    }
}

struct OpenChat: AppIntent {
    static var title: LocalizedStringResource = "Apri la chat"
    static var isDiscoverable: Bool = false

    // L'app, sempre attiva in background, vede il file e apre la finestra.
    func perform() async throws -> some IntentResult {
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        try? Data().write(to: Plan.folder.appendingPathComponent("apri-chat"))
        return .result()
    }
}

struct OpenSettings: AppIntent {
    static var title: LocalizedStringResource = "Apri le impostazioni"
    static var isDiscoverable: Bool = false

    func perform() async throws -> some IntentResult {
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        try? Data().write(to: Plan.folder.appendingPathComponent("apri-impostazioni"))
        return .result()
    }
}

struct Entry: TimelineEntry {
    let date: Date
    let info: BatteryInfo?
    let plan: Plan?
    var spinning = false
    var angle = 0.0
}

struct Provider: TimelineProvider {
    private func now() -> Entry { Entry(date: .now, info: BatteryInfo.read(), plan: Plan.load()) }
    func placeholder(in context: Context) -> Entry { Entry(date: .now, info: nil, plan: nil) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(now()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        // Ogni nuova lettura fa un giro in più: la linea ruota comparendo e poi sparendo.
        let turn = UserDefaults.standard.integer(forKey: "giro") + 1
        UserDefaults.standard.set(turn, forKey: "giro")
        let angle = Double(turn % 1000) * 720
        var first = now()
        first.spinning = true
        first.angle = angle
        var entries = [first, Entry(date: first.date.addingTimeInterval(2), info: first.info, plan: first.plan,
                                    angle: angle + 360)]
        // Poi un passo ogni 4 minuti: il tempo rimasto scorre senza dover ricaricare il widget.
        // Quando qualcosa cambia davvero lo ricarica l'app: qui basta una volta ogni 20 minuti.
        if let info = first.info {
            for minute in stride(from: 4, through: 20, by: 4) where !info.plugged {
                var later = info
                later.elapsed = minute
                entries.append(Entry(date: first.date.addingTimeInterval(Double(minute) * 60), info: later,
                                     plan: first.plan, angle: angle + 360))
            }
        }
        completion(Timeline(entries: entries, policy: .after(first.date.addingTimeInterval(20 * 60))))
    }
}

struct FluxView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    let entry: Entry

    var body: some View {
        if let i = entry.info {
            let style = Style.load()
            let advice = Advice.make(level: i.level, plugged: i.plugged, plan: entry.plan,
                                     gaming: Gaming.on,
                                     needsPermission: Strict.on && (!i.plugged || (i.chargeWatts ?? 60) < 60) && !ProcessInfo.processInfo.isLowPowerModeEnabled,
                                     limit: ChargeLimit.current, usage: Usage.load(), now: entry.date)
            let onColor = style.paint(advice.tone) == "pieno" && mode == .fullColor
            BatteryCard(level: i.level, plugged: i.plugged, advice: advice,
                        autonomy: Autonomy.short(i, usage: Usage.load()), clock: Autonomy.clock(i, usage: Usage.load()), chargeWatts: i.chargeWatts, spinning: entry.spinning, angle: entry.angle,
                        style: style, wide: family == .systemMedium, apps: TopApp.load(),
                        note: TopApp.result(now: entry.date), onColor: onColor) { color in
                HStack(spacing: 2) {
                    button(.home, "house", "Casa", color, style)
                    button(.out, "figure.walk", "Esco", color, style)
                    button(.game, "gamecontroller", "Gioco", color, style)
                    Button(intent: OpenChat()) { KeyLabel(symbol: "bubble.left", name: "Chat", color: color, named: !style.hideKeyNames) }
                        .buttonStyle(.plain)
                }
            } close: { app in
                Button(intent: CloseApp(app.pid)) { CloseMark() }.buttonStyle(.plain)
            }
            // La rotellina nell'angolo apre le impostazioni.
            .overlay(alignment: .topTrailing) {
                Button(intent: OpenSettings()) {
                    Image(systemName: "gearshape.fill").font(.system(size: 10.5))
                        .foregroundStyle(onColor ? Color.white.opacity(0.82) : Color.primary.opacity(0.55))
                        .frame(width: 18, height: 18)
                        .background((onColor ? Color.white : Color.primary).opacity(onColor ? 0.12 : 0.06), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .offset(x: 5, y: -5)
            }
            // Lo sfondo resta rimovibile: con lo stile widget "Trasparente" macOS mette il suo vetro.
            .containerBackground(for: .widget) { CardBackground(style: style, tone: advice.tone, level: i.level) }
        } else {
            Text("Batteria non disponibile").font(.caption)
                .containerBackground(for: .widget) { Color.clear }
        }
    }

    private func button(_ kind: Plan.Kind, _ symbol: String, _ name: String, _ color: Color, _ style: Style) -> some View {
        let on = switch kind {
        case .out: Strict.on
        case .game: Gaming.on
        default: entry.plan?.kind == kind && !Strict.on
        }
        return Button(intent: ChoosePlan(kind)) { KeyLabel(symbol: symbol, name: name, on: on, color: color, named: !style.hideKeyNames) }
            .buttonStyle(.plain)
    }
}

@main
struct FluxWidget: Widget {
    var body: some WidgetConfiguration {
        // Il nome interno resta quello di prima: cambiandolo sparirebbero i widget già sulla scrivania.
        StaticConfiguration(kind: "BatteriaSana", provider: Provider()) { entry in
            FluxView(entry: entry)
                // Un clic sul resto del widget apre l'app; i tasti fanno solo il loro lavoro.
                .widgetURL(URL(string: "batteriasana://apri"))
        }
        .configurationDisplayName("Flux")
        .description("Consigli rapidi per la tua batteria.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
