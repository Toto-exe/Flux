import SwiftUI
import WidgetKit

/// Icona nella barra dei menu, mostrata solo se l'utente la vuole.
final class StatusBar: NSObject, NSMenuDelegate {
    static let shared = StatusBar()
    private var item: NSStatusItem?

    func apply() {
        if Prefs.bool("barra", false) {
            if item == nil {
                let new = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                new.button?.imagePosition = .imageLeading
                let menu = NSMenu()
                // Le stesse voci dei tasti del widget.
                for (title, symbol, action) in [("Casa", "house", #selector(home)), ("Esco", "figure.walk", #selector(out)),
                                                ("Gioco", "gamecontroller", #selector(game)), ("Chat", "bubble.left", #selector(chat)),
                                                ("Impostazioni", "gearshape", #selector(settings))] {
                    if title == "Chat" { menu.addItem(.separator()) }
                    let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
                    entry.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
                    entry.target = self
                    menu.addItem(entry)
                }
                menu.addItem(.separator())
                menu.addItem(NSMenuItem(title: "Esci da Flux", action: #selector(NSApplication.terminate(_:)), keyEquivalent: ""))
                menu.delegate = self
                new.menu = menu
                item = new
            }
            if let level = BatteryInfo.read()?.level { update(level: level, advice: Monitor.shared.advice) }
        } else if let item {
            NSStatusBar.system.removeStatusItem(item)
            self.item = nil
        }
    }

    /// Solo il logo: quando conta si colora. La percentuale non la mostro.
    func update(level: Int, advice: Advice?) {
        guard let button = item?.button else { return }
        let alert = Logo.alert(advice)
        button.image = Logo.image(size: 18, color: alert ?? Logo.color)
        button.toolTip = advice.map { "\($0.title). \($0.detail)" }
        button.title = ""
    }

    /// La spunta segna le modalità accese, come sul widget.
    func menuNeedsUpdate(_ menu: NSMenu) {
        let on = ["Casa": Plan.load()?.kind == .home && !Strict.on, "Esco": Strict.on, "Gioco": Gaming.on]
        for entry in menu.items { entry.state = on[entry.title] == true ? .on : .off }
    }

    // Toccare di nuovo una voce accesa la spegne.
    @objc private func home() {
        Plan.save(Plan.load()?.kind == .home ? nil : Plan.make(.home))
        applyChoice()
    }

    @objc private func out() {
        if Strict.on {
            Strict.set(false)
            if let kind = Plan.load()?.kind, kind == .out || kind == .back { Plan.save(nil) }
        } else {
            Plan.save(Plan.make(.out))
        }
        applyChoice()
    }

    @objc private func game() {
        Gaming.set(!Gaming.on)
        applyChoice()
    }

    private func applyChoice() {
        Monitor.shared.refresh()
        WidgetCenter.shared.reloadAllTimelines()   // il tasto acceso cambia subito anche lì
    }

    @objc private func chat() { AppDelegate.ask() }
    @objc private func settings() { MainWindow.show() }
}
