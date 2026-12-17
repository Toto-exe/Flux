import SwiftUI

/// Icona nella barra dei menu, mostrata solo se l'utente la vuole.
final class StatusBar: NSObject {
    static let shared = StatusBar()
    private var item: NSStatusItem?

    func apply() {
        if Prefs.bool("barra", false) {
            if item == nil {
                let new = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                new.button?.imagePosition = .imageLeading
                let menu = NSMenu()
                for (title, action) in [("Chat", #selector(chat)), ("Impostazioni…", #selector(settings))] {
                    let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
                    entry.target = self
                    menu.addItem(entry)
                }
                menu.addItem(.separator())
                menu.addItem(NSMenuItem(title: "Esci", action: #selector(NSApplication.terminate(_:)), keyEquivalent: ""))
                new.menu = menu
                item = new
            }
            if let level = BatteryInfo.read()?.level { update(level: level, advice: Monitor.shared.advice) }
        } else if let item {
            NSStatusBar.system.removeStatusItem(item)
            self.item = nil
        }
    }

    /// Quando conta, il logo si colora e compare la percentuale.
    func update(level: Int, advice: Advice?) {
        guard let button = item?.button else { return }
        let alert = Logo.alert(advice)
        button.image = Logo.image(size: 18, color: alert ?? Logo.color)
        button.toolTip = advice.map { "\($0.title). \($0.detail)" }
        button.title = alert != nil || Prefs.bool("barraPercento", false) ? " \(level)%" : ""
    }

    @objc private func chat() { AppDelegate.ask() }
    @objc private func settings() { MainWindow.show() }
}
