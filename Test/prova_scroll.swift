import SwiftUI

/// Controlla che la lista resti in fondo quando arrivano righe nuove.
final class Model: ObservableObject {
    @Published var rows = Array(0..<30)
    @Published var typing = false
}

struct Demo: View {
    @ObservedObject var model: Model
    var body: some View {
        BottomScroll(changes: [model.rows.count, model.typing ? 1 : 0]) {
            VStack(spacing: 8) {
                ForEach(model.rows, id: \.self) { Text("Messaggio \($0)").padding(8) }
                if model.typing { Text("sta scrivendo…").padding(8) }
            }
        }
        .frame(width: 300, height: 300)
    }
}

@main
struct Prova {
    @MainActor static func main() {
        _ = NSApplication.shared
        let model = Model()
        let host = NSHostingView(rootView: Demo(model: model))
        let window = NSWindow(contentRect: NSRect(x: -3000, y: -3000, width: 300, height: 300),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        window.orderFrontRegardless()

        func find(_ view: NSView) -> NSScrollView? {
            (view as? NSScrollView) ?? view.subviews.lazy.compactMap(find).first
        }
        func wait(_ s: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: s)) }
        /// Quanti punti mancano per arrivare in fondo.
        func report(_ name: String) {
            wait(1.2)
            guard let scroll = find(host), let doc = scroll.documentView else { print(name, "scroll non trovato"); return }
            let visible = scroll.contentView.bounds
            let missing = doc.isFlipped ? doc.frame.height - visible.maxY : visible.minY
            print(name, "mancano", Int(missing), "punti; contenuto alto", Int(doc.frame.height))
        }
        report("apertura:")
        model.typing = true; report("sta scrivendo:")
        model.typing = false; model.rows.append(30); report("risposta:")
        find(host)?.contentView.scroll(to: .zero); find(host).map { $0.reflectScrolledClipView($0.contentView) }
        report("risalito in cima:")
        model.rows.append(31); report("nuovo messaggio:")
    }
}
