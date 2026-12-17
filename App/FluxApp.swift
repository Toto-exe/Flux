import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static var panel: NSPanel?
    private static weak var shared: AppDelegate?

    override init() {
        super.init()
        Self.shared = self
    }

    private static var clickMonitor: Any?

    func windowDidResignKey(_ notification: Notification) {
        DispatchQueue.main.async { Self.closeChat() }
    }

    /// Chiude la chat e libera la memoria della finestra.
    static func closeChat() {
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
        panel?.delegate = nil
        panel?.orderOut(nil)
        panel?.contentViewController = nil
        panel = nil
    }

    static func ask() {
        if panel == nil {
            let p = NSPanel(contentViewController: NSHostingController(rootView: AskView()))
            p.styleMask = [.titled, .closable, .fullSizeContentView]
            p.titlebarAppearsTransparent = true
            p.titleVisibility = .hidden
            p.isMovableByWindowBackground = true
            p.isOpaque = false
            p.backgroundColor = .clear
            for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                p.standardWindowButton(button)?.isHidden = true
            }
            p.title = "Flux"
            p.level = .floating
            p.isReleasedWhenClosed = false
            p.hidesOnDeactivate = false
            p.center()
            p.delegate = shared
            // I clic nelle altre app o sulla scrivania chiudono la finestra.
            clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { _ in
                closeChat()
            }
            panel = p
        }
        NSApp.activate(ignoringOtherApps: true)
        panel?.makeKeyAndOrderFront(nil)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = Cleaner.shared
        _ = Monitor.shared
        StatusBar.shared.apply()
        Brain.reset()
        // La prima volta mi metto da sola all'avvio del Mac: non serve più aprirmi.
        if !UserDefaults.standard.bool(forKey: "avvioImpostato") {
            Monitor.shared.setLogin(true)
            if Monitor.shared.loginEnabled { UserDefaults.standard.set(true, forKey: "avvioImpostato") }
        }
    }

    // Uscendo, rimetto normali le app rallentate.
    func applicationWillTerminate(_ notification: Notification) {
        Optimizer.shared.restoreAll()
        Memory.save()
        Report.shared.save()
    }

    // Riaprendo l'app da Applicazioni si aprono le impostazioni.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MainWindow.show()
        return false
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        // Comandi da Terminale o Comandi Rapidi: batteriasana://esco, casa, gioco, normale.
        let phrases = ["esco": "esco", "casa": "sto a casa", "gioco": "gioco", "normale": "togli il risparmio"]
        for host in urls.compactMap(\.host) {
            if host == "scrivi" { Self.ask() }
            if host == "apri" { MainWindow.show() }
            if let phrase = phrases[host] { _ = Monitor.shared.say(phrase) }
        }
    }
}

@main
struct FluxApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    // L'icona nella barra dei menu c'è solo se l'utente la accende.
    var body: some Scene {
        Settings { EmptyView() }
    }
}

