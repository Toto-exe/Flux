import SwiftUI
import WidgetKit

enum MainWindow {
    private static var window: NSWindow?
    private static var closeObserver: NSObjectProtocol?

    static func show() {
        AppDelegate.closeChat()
        if window == nil {
            let new = NSWindow(contentViewController: NSHostingController(rootView: MainView()))
            new.title = "Flux"
            new.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
            new.isReleasedWhenClosed = false
            new.center()
            window = new
            // Alla chiusura libero la finestra per occupare meno memoria.
            closeObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification, object: new, queue: .main) { _ in
                    DispatchQueue.main.async {
                        window?.contentViewController = nil
                        window = nil
                        if let observer = closeObserver { NotificationCenter.default.removeObserver(observer) }
                        closeObserver = nil
                    }
                }
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

struct MainView: View {
    enum Page: String, CaseIterable, Identifiable {
        case widget = "Widget", report = "Monitoraggio", preferences = "Preferenze", stats = "Statistiche", chat = "Chat", logo = "Logo"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .widget: "square.grid.2x2"
            case .report: "chart.bar"
            case .stats: "chart.line.uptrend.xyaxis"
            case .chat: "bubble.left"
            case .preferences: "slider.horizontal.3"
            case .logo: "water.waves"
            }
        }
    }
    @State private var page: Page = Energy.shared.allowed ? .widget : .preferences

    var body: some View {
        NavigationSplitView {
            List(Page.allCases, selection: $page) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
                .navigationSplitViewColumnWidth(170)
        } detail: {
            Group {
                switch page {
                case .widget: WidgetPage()
                case .report: ReportPage()
                case .stats: StatsPage()
                case .chat: ChatPage()
                case .preferences: PreferencesPage()
                case .logo: LogoPage()
                }
            }
            .navigationTitle(page.rawValue)
        }
        .frame(width: 620, height: 520)
    }
}

struct WidgetPage: View {
    @State private var style = Style.load()
    @State private var alert = false

    private var level: Int { alert ? 14 : Monitor.shared.info?.level ?? 80 }
    private var advice: Advice {
        alert ? Advice(title: "Carica ora", detail: "Sei sotto il 20%", tone: .bad)
              : Monitor.shared.advice ?? Advice(title: "Tutto bene", detail: "Anteprima", tone: .good)
    }

    private func preview(wide: Bool) -> some View {
        let onColor = style.paint(advice.tone) == "pieno"
        return BatteryCard(level: level, plugged: !alert && (Monitor.shared.info?.plugged ?? false), advice: advice,
                           autonomy: alert ? "≈ 1h 10 rimaste" : Monitor.shared.info.map { Autonomy.short($0, usage: Usage.load()) } ?? "",
                           clock: alert ? "1:10" : Monitor.shared.info.map { Autonomy.clock($0, usage: Usage.load()) } ?? "",
                           chargeWatts: alert ? nil : Monitor.shared.info?.chargeWatts,
                           style: style, wide: wide, apps: TopApp.load(), onColor: onColor,
                           keys: { KeyRow(color: $0, named: !style.hideKeyNames) }, close: { _ in CloseMark() })
            .padding(14)
            .frame(width: wide ? 345 : 170, height: 170)
            .background(CardBackground(style: style, tone: advice.tone, level: level))
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
    }

    @State private var wide = false

    var body: some View {
        Form {
            Section {
                HStack { Spacer(); preview(wide: wide); Spacer() }
                    .padding(.vertical, 6)
                Picker("Anteprima", selection: $wide) {
                    Text("Piccolo").tag(false)
                    Text("Medio").tag(true)
                }
                .pickerStyle(.segmented)
                Toggle("Prova come appare quando c'è un allarme", isOn: $alert)
            }
            Section("Stile") {
                Picker("Disegno", selection: $style.layout) {
                    Text("Impatto").tag("impatto")
                    Text("Anello").tag("anello")
                    Text("Barra").tag("barra")
                }
                .pickerStyle(.segmented)
                Picker("Sfondo", selection: $style.background) {
                    Text("Vetro").tag("vetro")
                    Text("Sfumato").tag("sfumato")
                    Text("Colore pieno").tag("pieno")
                }
                .pickerStyle(.segmented)
                Picker("Colore di Flux", selection: $style.accent) {
                    ForEach(Style.accents, id: \.self) { Text(Style.name($0)).tag($0) }
                }
                Picker("Numero grande", selection: $style.hero) {
                    Text("Carica %").tag("percento")
                    Text("Tempo rimasto").tag("tempo")
                }
                .pickerStyle(.segmented)
            }
            Section("Dettagli") {
                Picker("Spessore del numero", selection: $style.weight) {
                    Text("Sottile").tag("sottile")
                    Text("Medio").tag("medio")
                    Text("Pieno").tag("pieno")
                }
                .pickerStyle(.segmented)
                Picker("Barra", selection: $style.barStyle) {
                    Text("Normale").tag("normale")
                    Text("Sottile").tag("sottile")
                    Text("Nessuna").tag("nessuna")
                }
                .pickerStyle(.segmented)
            }
            Section("Cosa mostrare") {
                Toggle("Allarme a tutto colore quando è importante", isOn: $style.alarm)
                Toggle("Seconda riga (autonomia)", isOn: $style.showTime)
                Toggle("Frase di consiglio", isOn: $style.showDetail)
                Toggle("Tasti Casa, Esco, Gioco, Chat", isOn: $style.showKeys)
                Toggle("Nascondi i nomi dei tasti (solo icone)", isOn: $style.hideKeyNames)
                Toggle("App che consumano (widget medio)", isOn: $style.showApps)
            }
            Text("Per aggiungerlo: clic destro sulla scrivania, Modifica widget, Flux. Trovi la misura piccola e media.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .onChange(of: style) { _, new in
            new.save()
            WidgetCenter.shared.reloadAllTimelines()
            StatusBar.shared.apply()
        }
    }
}

struct ChatPage: View {
    @AppStorage("chatOpacita") private var opacity = 0.75
    @AppStorage("chatTasti") private var chips = true
    @AppStorage("chatAnimazioni") private var animations = true

    var body: some View {
        Form {
            Slider(value: $opacity, in: 0.4...1) { Text("Opacità dello sfondo") }
            Toggle("Tasti rapidi Casa, Esco, Gioco", isOn: $chips)
            Toggle("Animazioni dei messaggi", isOn: $animations)
            Button("Apri la chat") { AppDelegate.ask() }
        }
        .formStyle(.grouped)
    }
}

struct PreferencesPage: View {
    @ObservedObject private var monitor = Monitor.shared
    @ObservedObject private var cleaner = Cleaner.shared
    @AppStorage("notifiche") private var notifications = true
    @AppStorage("avvisoStop") private var sleepWarning = true
    @AppStorage("chiudiSchede") private var closeTabs = true
    @AppStorage("azioni") private var actions = true

    var body: some View {
        Form {
            Section {
                Toggle("Flux agisce sul Mac", isOn: $actions)
            } footer: {
                Text("Spento, Flux resta solo un monitoraggio: non cambia modalità energia, non chiude app o schede e non imposta il limite di carica.")
            }
            Group {
            Section("Far durare la batteria") {
                Picker("Limite di carica", selection: $monitor.limitChoice) {
                    Text("Automatico").tag(0)
                    ForEach([80, 85, 90, 95, 100], id: \.self) { Text("\($0)%").tag($0) }
                }
                if monitor.limit == nil {
                    Text("Per farlo gestire all'app serve il comando rapido «\(ChargeLimit.shortcutName(monitor.wantedLimit))».")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Button("Impostazioni Batteria di macOS") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
            EnergySection()
            Section("Chiusura automatica") {
                Toggle("A batteria chiudi le app ferme", isOn: $cleaner.auto)
                Stepper("A batteria dopo \(cleaner.minutes) minuti", value: $cleaner.minutes, in: 1...180)
                Stepper("Con Esco dopo \(cleaner.outMinutes) minuti", value: $cleaner.outMinutes, in: 1...180)
                Toggle("In carica chiudi le app che non uso", isOn: $cleaner.enabled)
                Picker("In carica dopo", selection: $cleaner.hours) {
                    ForEach([1, 2, 3, 4], id: \.self) { Text("\($0) ore").tag($0) }
                }
                Toggle("Chiudi anche le schede del browser che non c'entrano", isOn: $closeTabs)
                ForEach(Diary.recent(4).reversed(), id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
            }
            Section {
                ForEach(cleaner.keep, id: \.self) { id in
                    HStack(spacing: 8) {
                        if let icon = KeepList.icon(id) { Image(nsImage: icon).resizable().frame(width: 20, height: 20) }
                        Text(KeepList.name(id))
                        Spacer()
                        Button { cleaner.remove(id) } label: { Image(systemName: "minus.circle") }
                            .buttonStyle(.borderless)
                            .foregroundStyle(.secondary)
                            .help("Togli dalla lista")
                    }
                }
                Button { cleaner.add(KeepList.pick()) } label: { Label("Aggiungi app…", systemImage: "plus") }
            } header: {
                Text("App da non chiudere mai")
            } footer: {
                Text("Le scegli tu, anche se sono spente. Le altre vengono chiuse quando non le usi.")
            }
            }
            .disabled(!actions)
            Section("Generali") {
                Toggle("Notifiche", isOn: $notifications)
                Toggle("Avvisa se un'app impedisce lo stop", isOn: $sleepWarning)
                Toggle("Apri all'avvio", isOn: Binding(get: { monitor.loginEnabled }, set: { monitor.setLogin($0) }))
                Button("Esci da Flux") { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
    }
}
