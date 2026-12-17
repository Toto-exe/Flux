import SwiftUI
import WidgetKit

/// Sfondo del widget: vetro, sfumato o a tutto colore.
struct CardBackground: View {
    var style: Style
    var tone: Advice.Tone
    var level: Int

    var body: some View {
        let color = style.tint(tone, level: level)
        switch style.paint(tone) {
        case "pieno":
            // Il giallo va scurito di più, altrimenti il bianco non si legge.
            LinearGradient(colors: [color.mix(with: .black, by: color == .yellow || color == .mint ? 0.28 : 0.06),
                                    color.mix(with: .black, by: 0.46)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        case "sfumato":
            LinearGradient(colors: [color.opacity(0.06), color.opacity(0.34)], startPoint: .top, endPoint: .bottom)
                .background(.background)
        default:
            LinearGradient(colors: [Color.primary.opacity(0.02), Color.primary.opacity(0.09)],
                           startPoint: .top, endPoint: .bottom)
                .background(.background)
        }
    }
}

/// Cerchietto con una linea che gira sul contorno: compare mentre ricalcolo l'autonomia.
struct RefreshRing: View {
    var color: Color

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.25), lineWidth: 1.8)
            Circle().trim(from: 0, to: 0.3)
                .stroke(color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        }
        .frame(width: 9, height: 9)
        .accessibilityLabel("Ricalcolo in corso")
    }
}

/// Il disegno del widget; l'app lo usa anche per l'anteprima.
struct BatteryCard<Keys: View, Close: View>: View {
    var level: Int
    var plugged: Bool
    var advice: Advice
    var autonomy = ""
    var clock = ""
    /// Pieno solo se sto caricando con meno di 96 W; sotto i 60 la carica è lenta.
    var chargeWatts: Int? = nil
    /// Vero nei due secondi in cui ricalcolo; l'angolo fa girare la linea.
    var spinning = false
    var angle = 0.0
    var style: Style
    var wide: Bool
    var apps: [TopApp]
    var note = ""
    /// Vero quando sotto c'è lo sfondo a tutto colore: le scritte diventano bianche.
    var onColor = false
    @ViewBuilder var keys: (Color) -> Keys
    @ViewBuilder var close: (TopApp) -> Close

    private var tint: Color { onColor ? .white : style.tint(advice.tone, level: level) }
    private var urgent: Bool { advice.tone != .good }
    private var showsTime: Bool { style.hero == "tempo" && !clock.isEmpty }

    var body: some View {
        Group {
            if wide { medium } else {
                switch style.layout {
                case "anello": smallRing
                case "barra": smallBar
                default: smallImpact
                }
            }
        }
        .foregroundStyle(onColor ? AnyShapeStyle(Color.white) : AnyShapeStyle(.primary))
    }

    // Impatto: un numero enorme; se c'è un problema, il problema sta in cima.
    private var smallImpact: some View {
        VStack(alignment: .leading, spacing: 0) {
            if urgent { headline(size: 14).padding(.trailing, 18) }
            hero(size: style.showKeys ? 40 : 58)
            if style.showTime || chargeWatts != nil { secondLine }
            Spacer(minLength: 2)
            if !urgent { headline(size: 13) }
            if style.showDetail { detail(lines: style.showKeys ? 1 : 2) }
            Spacer(minLength: 5)
            bar
            if style.showKeys {
                Spacer(minLength: 5)
                keys(tint)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // Anello: tutto centrato su un solo asse.
    private var smallRing: some View {
        VStack(spacing: 0) {
            ring(size: style.showKeys ? 56 : 80)
            Spacer(minLength: 3)
            headline(size: 13).frame(maxWidth: .infinity)
            if style.showTime || chargeWatts != nil { secondLine }
            if style.showDetail { detail(lines: style.showKeys ? 1 : 2).multilineTextAlignment(.center) }
            if style.showKeys {
                Spacer(minLength: 5)
                keys(tint)
            }
        }
    }

    // Barra: asciutto, tutto allineato a sinistra.
    private var smallBar: some View {
        VStack(alignment: .leading, spacing: 0) {
            hero(size: 32)
            bar
            Spacer(minLength: 6)
            headline(size: 13)
            if style.showTime || chargeWatts != nil { secondLine }
            if style.showDetail { detail(lines: style.showKeys ? 1 : 2) }
            if style.showKeys {
                Spacer(minLength: 5)
                keys(tint)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // Medio: il numero a sinistra, consiglio, consumi e tasti a destra.
    private var medium: some View {
        HStack(spacing: 14) {
            VStack(alignment: style.layout == "anello" ? .center : .leading, spacing: 5) {
                if style.layout == "anello" {
                    ring(size: 90)
                } else {
                    hero(size: style.layout == "impatto" ? 52 : 38)
                    bar
                }
                if style.showTime || chargeWatts != nil { secondLine }
            }
            .frame(width: 112)
            VStack(alignment: .leading, spacing: 0) {
                headline(size: urgent ? 16 : 14).padding(.trailing, 18)
                if !note.isEmpty {
                    Text(note).font(.system(size: 10, weight: .semibold)).foregroundStyle(tint)
                        .lineLimit(1).minimumScaleFactor(0.7)
                } else if style.showDetail { detail(lines: style.showApps ? 1 : 3) }
                Spacer(minLength: 4)
                if style.showApps { appList }
                Spacer(minLength: 4)
                if style.showKeys { keys(tint) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private var appList: some View {
        if apps.isEmpty {
            Text("Nessuna app pesante").font(.system(size: 10)).foregroundStyle(.tertiary)
        } else {
            VStack(spacing: 1) {
                ForEach(apps.prefix(style.showKeys ? 3 : 5), id: \.pid) { app in
                    HStack(spacing: 4) {
                        Text(app.name).font(.system(size: 10, weight: .medium)).lineLimit(1)
                        Spacer(minLength: 4)
                        Text("CPU \(app.cpu)%").font(.system(size: 9).monospacedDigit()).foregroundStyle(.secondary)
                        close(app)
                    }
                    .frame(height: 14)
                }
            }
        }
    }

    /// Il numero grande: la carica oppure il tempo che resta.
    private func hero(size: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(showsTime ? clock : "\(level)")
                .font(.system(size: size, weight: style.numberWeight, design: .rounded).monospacedDigit())
                .lineLimit(1).minimumScaleFactor(0.6)
                .widgetAccentable()
            Text(showsTime ? "h" : "%").font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
            if plugged {
                Image(systemName: chargeSymbol).font(.system(size: size * 0.3)).foregroundStyle(tint).widgetAccentable()
            }
        }
    }

    private var slow: Bool { chargeWatts.map { $0 < 60 } ?? false }
    private var chargeSymbol: String { slow ? "bolt.badge.clock.fill" : "bolt.fill" }

    /// Sotto il numero grande sta l'altro dato; con un caricatore debole conta di più dirlo.
    private var secondLine: some View {
        HStack(spacing: 4) {
            valueLine
            if chargeWatts.map({ $0 >= 90 }) ?? true {
                RefreshRing(color: tint)
                    .rotationEffect(.degrees(angle))
                    .opacity(spinning ? 1 : 0)
                    .animation(.linear(duration: 1), value: angle)
            }
        }
    }

    @ViewBuilder private var valueLine: some View {
        if let chargeWatts {
            Text(BatteryInfo.chargeLabel(chargeWatts, estimate: showsTime ? "se stacchi · \(level)%" : autonomy)).font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(onColor ? .white : slow ? .orange : tint).lineLimit(1).minimumScaleFactor(0.7).widgetAccentable()
        } else { otherValue }
    }

    @ViewBuilder private var otherValue: some View {
        let text = showsTime ? (plugged ? "se stacchi" : "rimaste") + " · \(level)%" : autonomy
        if !text.isEmpty {
            Text(text).font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                .foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.7).widgetAccentable()
        }
    }

    private func headline(size: CGFloat) -> some View {
        HStack(spacing: 4) {
            if urgent {
                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: size - 2))
                    .foregroundStyle(tint).widgetAccentable()
            }
            Text(advice.title).font(.system(size: size, weight: urgent ? .heavy : .semibold))
                .lineLimit(1).minimumScaleFactor(0.65)
        }
    }

    private var track: Color { (onColor ? Color.white : Color.primary).opacity(onColor ? 0.25 : 0.1) }

    @ViewBuilder private var bar: some View {
        if style.barStyle != "nessuna" {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(track)
                    Capsule().fill(tint.gradient).frame(width: g.size.width * CGFloat(level) / 100).widgetAccentable()
                }
            }
            .frame(height: style.barStyle == "sottile" ? 2.5 : 6)
        }
    }

    private func ring(size: CGFloat) -> some View {
        let line = size / 10
        return ZStack {
            Circle().stroke((onColor ? Color.white : Color.primary).opacity(onColor ? 0.25 : 0.08), lineWidth: line)
            Circle().trim(from: 0, to: CGFloat(level) / 100)
                .stroke(tint.gradient, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .widgetAccentable()
            Text(showsTime ? clock : "\(level)")
                .font(.system(size: size * (showsTime ? 0.25 : 0.36), weight: style.numberWeight, design: .rounded).monospacedDigit())
            // Il fulmine sta sotto il numero senza spostarlo dal centro.
            if plugged { Image(systemName: chargeSymbol).font(.system(size: size * 0.11)).offset(y: size * 0.27) }
        }
        .padding(line / 2)
        .frame(width: size, height: size)
    }

    private func detail(lines: Int) -> some View {
        Text(advice.detail).font(.system(size: 10)).foregroundStyle(.secondary)
            .lineLimit(lines).minimumScaleFactor(0.75)
    }
}

/// Aspetto di un tasto del widget.
struct KeyLabel: View {
    var symbol: String
    var name: String
    var on = false
    var color: Color
    var named: Bool

    var body: some View {
        VStack(spacing: 1) {
            Image(systemName: symbol).font(.system(size: named ? 12 : 14)).frame(height: named ? 14 : 20)
            if named { Text(name).font(.system(size: 8.5, weight: .medium)) }
        }
        .foregroundStyle(on ? AnyShapeStyle(color) : AnyShapeStyle(.secondary))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 2)
        .background(on ? color.opacity(0.2) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .accessibilityLabel(name)
    }
}

/// Tasti finti per l'anteprima.
struct KeyRow: View {
    var color: Color
    var named: Bool
    var body: some View {
        HStack(spacing: 2) {
            KeyLabel(symbol: "house", name: "Casa", on: true, color: color, named: named)
            KeyLabel(symbol: "figure.walk", name: "Esco", color: color, named: named)
            KeyLabel(symbol: "gamecontroller", name: "Gioco", color: color, named: named)
            KeyLabel(symbol: "bubble.left", name: "Chat", color: color, named: named)
        }
    }
}

struct CloseMark: View {
    var body: some View {
        Image(systemName: "xmark.circle.fill").font(.system(size: 11)).foregroundStyle(.tertiary)
            .contentShape(Rectangle())
    }
}
