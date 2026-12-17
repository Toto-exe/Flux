import SwiftUI

/// Personalizzazione del widget, condivisa tra app e widget.
struct Style: Codable, Equatable {
    var accent = "verde"
    var layout = "impatto"      // impatto, anello, barra
    var background = "vetro"    // vetro, sfumato, pieno
    var hero = "percento"       // il numero grande: percento o tempo
    var alarm = true            // quando conta, tutto il widget diventa arancio o rosso
    var showKeys = true
    var hideKeyNames = true     // nei tasti restano solo le icone
    var showDetail = true
    var showTime = true
    var showApps = true
    var weight = "pieno"        // spessore del numero: sottile, medio, pieno
    var barStyle = "normale"    // normale, sottile, nessuna

    static let accents = ["auto", "sistema", "verde", "turchese", "blu", "viola", "rosa", "arancio", "grafite"]

    static func name(_ accent: String) -> String {
        accent == "auto" ? "Automatico" : accent.capitalized
    }

    /// Risparmio energetico acceso (da macOS o da "Esco").
    static var saving: Bool { ProcessInfo.processInfo.isLowPowerModeEnabled || Strict.on }

    func color(level: Int) -> Color {
        switch accent {
        // Automatico: rosso e arancio a batteria bassa, giallo in risparmio, poi menta e verde.
        case "auto": level <= 20 ? .red : level <= 40 ? .orange : Self.saving ? .yellow : level <= 60 ? .mint : .green
        // Sistema: il colore scelto nelle Impostazioni di macOS > Aspetto.
        case "sistema": Color(nsColor: .controlAccentColor)
        case "turchese": .teal
        case "blu": .blue
        case "viola": .purple
        case "rosa": .pink
        case "arancio": .orange
        case "grafite": .gray
        default: .green
        }
    }

    func tint(_ tone: Advice.Tone, level: Int) -> Color {
        switch tone {
        case .good: color(level: level)
        case .warn: .orange
        case .bad: .red
        }
    }

    var numberWeight: Font.Weight {
        switch weight {
        case "sottile": .light
        case "medio": .medium
        default: .bold
        }
    }

    /// Che sfondo usare adesso.
    func paint(_ tone: Advice.Tone) -> String { alarm && tone != .good ? "pieno" : background }

    init() {}

    // Chi ha già salvato le sue scelte non le perde quando ne aggiungo di nuove.
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? box.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        accent = read(.accent, accent)
        layout = read(.layout, layout)
        background = read(.background, background)
        hero = read(.hero, hero)
        alarm = read(.alarm, alarm)
        showKeys = read(.showKeys, showKeys)
        hideKeyNames = read(.hideKeyNames, hideKeyNames)
        showDetail = read(.showDetail, showDetail)
        showTime = read(.showTime, showTime)
        showApps = read(.showApps, showApps)
        weight = read(.weight, weight)
        barStyle = read(.barStyle, barStyle)
    }

    private static var file: URL { Plan.folder.appendingPathComponent("stile.json") }

    static func load() -> Style {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Style.self, from: $0) } ?? Style()
    }

    func save() {
        try? FileManager.default.createDirectory(at: Plan.folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(self).write(to: Self.file, options: .atomic)
    }
}
