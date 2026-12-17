import SwiftUI

@main struct Preview {
    @MainActor static func main() {
        let apps = [TopApp(pid: 1, name: "Google Chrome", cpu: 41), TopApp(pid: 2, name: "Code", cpu: 12),
                    TopApp(pid: 3, name: "Claude", cpu: 8)]
        func card(_ level: Int, _ tone: Advice.Tone, layout: String = "impatto", back: String = "vetro",
                  hero: String = "percento", wide: Bool = false, keys: Bool = true, dark: Bool = true,
                  accent: String = "verde", weight: String = "pieno", bar: String = "normale",
                  watts: Int? = nil) -> some View {
            var style = Style()
            style.weight = weight; style.barStyle = bar
            style.layout = layout; style.background = back; style.hero = hero; style.showKeys = keys; style.accent = accent
            let title = tone == .good ? "Tutto bene" : tone == .warn ? "Porta il caricatore" : "Carica ora"
            return BatteryCard(level: level, plugged: level > 80, advice: Advice(title: title,
                        detail: tone == .bad ? "Sei sotto il 20%" : "Chiudi ciò che non usi", tone: tone),
                        autonomy: level > 80 ? "≈ 5h 40 se stacchi" : "≈ 6h 10 rimaste", clock: "6:10", chargeWatts: watts,
                        style: style, wide: wide, apps: apps, onColor: style.paint(tone) == "pieno",
                        keys: { KeyRow(color: $0, named: !style.hideKeyNames) }, close: { _ in CloseMark() })
                .padding(14).frame(width: wide ? 345 : 165, height: 165)
                .background(CardBackground(style: style, tone: tone, level: level))
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .environment(\.colorScheme, dark ? .dark : .light)
        }
        let all = VStack(spacing: 12) {
            HStack(spacing: 12) { card(76, .good); card(76, .good, weight: "sottile", bar: "sottile")
                card(63, .good, weight: "medio", bar: "nessuna"); card(14, .bad) }
            HStack(spacing: 12) { card(86, .good, watts: 60); card(88, .good, layout: "anello", watts: 70)
                card(90, .good, back: "pieno", watts: 94); card(83, .good, layout: "barra", watts: 20) }
        }.padding(14).background(Color(white: 0.35))
        let r = ImageRenderer(content: all); r.scale = 2
        let data = NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!
        try! data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
}
