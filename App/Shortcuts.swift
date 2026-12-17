import AppIntents

// Comandi già pronti in Comandi Rapidi, Spotlight e Siri: non serve aprire l'app.

struct EscoIntent: AppIntent {
    static var title: LocalizedStringResource = "Esco (risparmio energetico)"
    static var description = IntentDescription("Accende il risparmio energetico finché non lo togli.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: Monitor.shared.say("esco")))
    }
}

struct CasaIntent: AppIntent {
    static var title: LocalizedStringResource = "Sono a casa"

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: Monitor.shared.say("sto a casa")))
    }
}

struct GiocoIntent: AppIntent {
    static var title: LocalizedStringResource = "Gioco"

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: Monitor.shared.say("gioco")))
    }
}

struct NormaleIntent: AppIntent {
    static var title: LocalizedStringResource = "Togli risparmio"

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: Monitor.shared.say("togli il risparmio")))
    }
}

struct StatoIntent: AppIntent {
    static var title: LocalizedStringResource = "Quanto dura la batteria"

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: Monitor.shared.say("quanto dura")))
    }
}

struct BatteriaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: EscoIntent(), phrases: ["Esco con \(.applicationName)"],
                    shortTitle: "Esco", systemImageName: "figure.walk")
        AppShortcut(intent: CasaIntent(), phrases: ["Sono a casa con \(.applicationName)"],
                    shortTitle: "Casa", systemImageName: "house")
        AppShortcut(intent: GiocoIntent(), phrases: ["Gioco con \(.applicationName)"],
                    shortTitle: "Gioco", systemImageName: "gamecontroller")
        AppShortcut(intent: NormaleIntent(), phrases: ["Togli il risparmio di \(.applicationName)"],
                    shortTitle: "Togli risparmio", systemImageName: "leaf")
        AppShortcut(intent: StatoIntent(), phrases: ["Quanto dura con \(.applicationName)"],
                    shortTitle: "Quanto dura", systemImageName: "battery.50percent")
    }
}
