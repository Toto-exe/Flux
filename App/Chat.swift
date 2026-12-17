import SwiftUI

struct Message: Identifiable {
    let id = UUID()
    var text: String
    var mine = false
    var apps: [TopApp] = []
    var search: URL?
}

/// La conversazione resta anche se la finestra viene liberata.
enum ChatHistory {
    static var messages = [Message(text: "Ciao! Dimmi cosa fai oggi, o chiedimi quello che vuoi.")]
}

struct TypingDots: View {
    @State private var up = false
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3) { i in
                Circle().frame(width: 6, height: 6)
                    .offset(y: up ? -3 : 2)
                    .animation(.easeInOut(duration: 0.35).repeatForever().delay(Double(i) * 0.12), value: up)
            }
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(.quaternary, in: Capsule())
        .onAppear { up = true }
    }
}

/// Compare e gira per un secondo e mezzo ogni volta che ricalcolo, poi sparisce.
struct SpinningRing: View {
    var tick: Date
    @State private var on = false
    @State private var angle = 0.0

    var body: some View {
        RefreshRing(color: .secondary)
            .rotationEffect(.degrees(angle))
            .opacity(on ? 1 : 0)
            .task(id: tick) {
                on = true
                withAnimation(.linear(duration: 1.5)) { angle += 720 }
                try? await Task.sleep(for: .seconds(1.5))
                withAnimation(.easeOut(duration: 0.2)) { on = false }
            }
    }
}

struct AskView: View {
    @State private var text = ""
    @State private var messages = ChatHistory.messages
    @State private var typing = false
    @State private var working: Set<Int32> = []
    @AppStorage("chatOpacita") private var opacity = 0.75
    @AppStorage("chatTasti") private var chips = true
    @AppStorage("chatAnimazioni") private var animations = true
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                LogoShape(mark: Logo.mark)
                    .fill((Logo.alert(Monitor.shared.advice) ?? Logo.color).map { Color(nsColor: $0) } ?? .primary)
                    .frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Flux").font(.system(size: 13, weight: .semibold))
                    TimelineView(.periodic(from: .now, by: 30)) { time in
                        if let info = BatteryInfo.read() {
                            HStack(spacing: 4) {
                                Text("\(info.level)% · " + (info.chargeWatts.map { BatteryInfo.chargeLabel($0, estimate: Autonomy.short(info, usage: Usage.load())) }
                                                             ?? Autonomy.short(info, usage: Usage.load())))
                                    .font(.system(size: 10).monospacedDigit()).foregroundStyle(.secondary)
                                SpinningRing(tick: time.date)
                            }
                        }
                    }
                }
                Spacer()
                Button { MainWindow.show() } label: {
                    Image(systemName: "gearshape").frame(width: 16, height: 16)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .help("Impostazioni")
            }
            chat
        }
        .padding(14)
        .frame(width: 320, height: 400)
        // Sfondo leggermente opaco, regolabile dalle impostazioni.
        .background {
            ZStack {
                Rectangle().fill(.regularMaterial)
                Color(nsColor: .windowBackgroundColor).opacity(opacity)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .ignoresSafeArea()
    }

    private var chat: some View {
        VStack(spacing: 10) {
            BottomScroll(changes: [messages.count, typing ? 1 : 0, working.count, text.isEmpty ? 0 : 1]) {
                VStack(spacing: 8) {
                    ForEach(messages) { m in bubble(m) }
                    if typing {
                        HStack { TypingDots(); Spacer() }
                            .transition(.scale(scale: 0.5, anchor: .bottomLeading).combined(with: .opacity))
                    }
                }
                .padding(.vertical, 4)
            }
            if chips { GlassEffectContainer {
              HStack(spacing: 6) {
                chip("house", "Casa", "sto a casa")
                chip("figure.walk", "Esco", "esco")
                chip("gamecontroller", "Gioco", "gioco")
                chip("stethoscope", "Diagnosi", "diagnosi")
              }
            } }
            TextField("Scrivi o chiedi qualcosa…", text: $text)
                .textFieldStyle(.plain)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .glassEffect(.regular.interactive(), in: Capsule())
                .focused($focused)
                .onSubmit { send(text); text = "" }
        }
        .onAppear { focused = true }
        .onChange(of: messages.count) { _, _ in ChatHistory.messages = Array(messages.suffix(30)) }
    }

    private func bubble(_ m: Message) -> some View {
        HStack {
            if m.mine { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 6) {
            Text(m.text)
                .font(.system(size: 13))
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(m.mine ? Style.load().color(level: Monitor.shared.info?.level ?? 80).opacity(0.2) : Color.primary.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 16))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                ForEach(m.apps, id: \.pid) { app in
                    Button(working.contains(app.pid) ? "Chiudo \(app.name)…" : "Chiudi \(app.name)") { close(app) }
                        .buttonStyle(.glass).controlSize(.small)
                        .disabled(working.contains(app.pid))
                }
                if let url = m.search {
                    Button("Controlla online", systemImage: "safari") { NSWorkspace.shared.open(url) }
                        .buttonStyle(.glass).controlSize(.small)
                }
            }
            if !m.mine { Spacer(minLength: 40) }
        }
        .transition(.scale(scale: 0.6, anchor: m.mine ? .bottomTrailing : .bottomLeading)
            .combined(with: .opacity))
    }

    /// Il tasto sparisce solo se l'app si è chiusa davvero.
    private func close(_ app: TopApp) {
        working.insert(app.pid)
        Task { @MainActor in
            let result = await Activity.shared.close(app.pid)
            working.remove(app.pid)
            withAnimation {
                if result.ok {
                    for i in messages.indices { messages[i].apps.removeAll { $0.pid == app.pid } }
                }
                messages.append(Message(text: result.text))
            }
        }
    }

    private func chip(_ symbol: String, _ label: String, _ phrase: String) -> some View {
        Button { send(phrase) } label: {
            Group {
                if Style.load().hideKeyNames {
                    Image(systemName: symbol).font(.system(size: 13)).frame(height: 16)
                } else {
                    Label(label, systemImage: symbol).font(.system(size: 11))
                }
            }
            .frame(maxWidth: .infinity)
        }
        .help(label)
        .accessibilityLabel(label)
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
    }

    private func send(_ phrase: String) {
        let phrase = phrase.trimmingCharacters(in: .whitespaces)
        guard !phrase.isEmpty, !typing else { return }
        let spring: Animation? = animations ? .spring(response: 0.35, dampingFraction: 0.65) : nil
        withAnimation(spring) {
            messages.append(Message(text: phrase, mine: true))
            typing = true
        }
        Task { @MainActor in
            if animations { try? await Task.sleep(for: .seconds(0.4)) }
            let reply = await Monitor.shared.reply(to: phrase)
            withAnimation(spring) {
                typing = false
                messages.append(Message(text: reply.text, apps: reply.apps, search: reply.search))
            }
        }
    }
}

