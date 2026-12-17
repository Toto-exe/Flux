import SwiftUI

/// Il segno di Flux: tre forme a scelta, disegnate su una griglia di 1024.
enum Mark: String, CaseIterable, Identifiable {
    case onda, anello, doppia
    var id: String { rawValue }

    var name: String {
        switch self {
        case .onda: "Onda"
        case .anello: "Anello"
        case .doppia: "Correnti"
        }
    }

    var width: CGFloat { self == .anello ? 92 : 112 }

    var line: Path {
        var p = Path()
        func move(_ x: CGFloat, _ y: CGFloat) { p.move(to: CGPoint(x: x, y: y)) }
        func curve(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat, _ x: CGFloat, _ y: CGFloat) {
            p.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
        }
        switch self {
        case .onda:
            move(330, 800); p.addLine(to: CGPoint(x: 330, y: 410))
            curve(330, 290, 390, 232, 482, 232); curve(570, 232, 600, 292, 682, 292); curve(722, 292, 752, 276, 778, 252)
            move(336, 530); curve(402, 478, 452, 476, 512, 506); curve(566, 534, 608, 532, 662, 494)
        case .anello:
            move(697, 276); curve(640, 232, 576, 210, 512, 210); curve(345, 210, 210, 345, 210, 512)
            curve(210, 679, 345, 814, 512, 814); curve(679, 814, 814, 679, 814, 512); curve(814, 470, 806, 431, 790, 395)
            move(350, 548); curve(398, 458, 462, 450, 512, 512); curve(562, 574, 626, 566, 674, 476)
        case .doppia:
            move(232, 440); curve(322, 322, 422, 322, 512, 412); curve(602, 502, 702, 502, 792, 384)
            move(232, 640); curve(322, 522, 422, 522, 512, 612); curve(602, 702, 702, 702, 792, 584)
        }
        return p
    }
}

struct LogoShape: Shape {
    var mark: Mark

    func path(in rect: CGRect) -> Path {
        let drawn = mark.line.strokedPath(StrokeStyle(lineWidth: mark.width, lineCap: .round, lineJoin: .round))
        let box = drawn.boundingRect
        let scale = min(rect.width / box.width, rect.height / box.height)
        return drawn.applying(CGAffineTransform(translationX: rect.midX - box.midX * scale,
                                                y: rect.midY - box.midY * scale).scaledBy(x: scale, y: scale))
    }
}

/// Forma, colore e avvisi scelti dall'utente.
enum Logo {
    static var mark: Mark { Mark(rawValue: UserDefaults.standard.string(forKey: "logo") ?? "") ?? .onda }

    /// Di base segue il colore di Flux; nil = adattivo (vetro e chiaro/scuro di macOS).
    static func color(named name: String) -> NSColor? {
        if name == "adattivo" { return nil }
        var style = Style.load()
        if name != "generale" { style.accent = name }
        return NSColor(style.color(level: BatteryInfo.read()?.level ?? 80))
    }

    static var color: NSColor? { color(named: UserDefaults.standard.string(forKey: "logoColore") ?? "generale") }

    /// Arancio o rosso quando il consiglio è importante.
    static func alert(_ advice: Advice?) -> NSColor? {
        guard Prefs.bool("logoAvvisi", true), let advice else { return nil }
        switch advice.tone {
        case .good: return nil
        case .warn: return .systemOrange
        case .bad: return .systemRed
        }
    }

    static func image(size: CGFloat, color: NSColor?) -> NSImage {
        let mark = mark
        let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.addPath(LogoShape(mark: mark).path(in: rect.insetBy(dx: 1, dy: 1)).cgPath)
            context.setFillColor((color ?? .black).cgColor)
            context.fillPath()
            return true
        }
        image.isTemplate = color == nil
        image.accessibilityDescription = "Flux"
        return image
    }
}

/// La pagina "Logo" delle impostazioni.
struct LogoPage: View {
    @AppStorage("logo") private var mark = Mark.onda.rawValue
    @AppStorage("logoColore") private var color = "generale"
    @AppStorage("logoAvvisi") private var alerts = true
    @AppStorage("barra") private var show = false
    @AppStorage("barraPercento") private var percent = false

    private var shape: Mark { Mark(rawValue: mark) ?? .onda }
    private var tint: Color { Logo.color(named: color).map { Color(nsColor: $0) } ?? .primary }

    var body: some View {
        Form {
            Section {
                HStack {
                    Spacer()
                    LogoShape(mark: shape).fill(tint)
                        .frame(width: 64, height: 64)
                        .padding(22)
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 26))
                    Spacer()
                }
                .padding(.vertical, 4)
            }
            Section("Personalizza") {
                HStack(spacing: 8) {
                    ForEach(Mark.allCases) { m in
                        Button { mark = m.rawValue } label: {
                            VStack(spacing: 6) {
                                LogoShape(mark: m).fill(m == shape ? tint : .secondary).frame(width: 28, height: 28)
                                Text(m.name).font(.caption)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color.primary.opacity(m == shape ? 0.08 : 0),
                                        in: RoundedRectangle(cornerRadius: 12))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                Picker("Colore", selection: $color) {
                    Text("Come il resto di Flux").tag("generale")
                    Text("Adattivo (vetro)").tag("adattivo")
                    ForEach(Style.accents, id: \.self) { Text(Style.name($0)).tag($0) }
                }
                Toggle("Diventa arancio o rosso quando serve attenzione", isOn: $alerts)
            }
            Section {
                Toggle("Mostra il logo nella barra dei menu", isOn: $show)
                Toggle("Mostra sempre la percentuale", isOn: $percent).disabled(!show)
            } header: {
                Text("Barra dei menu")
            } footer: {
                Text("L'icona dell'app segue lo stile scelto in Impostazioni di Sistema > Aspetto: chiaro, scuro, vetro o colorata.")
            }
        }
        .formStyle(.grouped)
        .onChange(of: [mark, color, "\(alerts)", "\(show)", "\(percent)"]) { _, _ in StatusBar.shared.apply() }
    }
}
