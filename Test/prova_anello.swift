import SwiftUI

/// A sinistra mentre ricalcola, a destra a riposo.
@main
struct Prova {
    @MainActor static func main() {
        _ = NSApplication.shared
        func card(_ spinning: Bool) -> some View {
            var style = Style()
            style.showKeys = true
            return BatteryCard(level: 76, plugged: false, advice: Advice(title: "Tutto bene", detail: "Chiudi ciò che non usi", tone: .good),
                               autonomy: "≈ 6h 14 rimaste", spinning: spinning, angle: 40,
                               style: style, wide: false, apps: [],
                               keys: { KeyRow(color: $0, named: false) }, close: { _ in CloseMark() })
                .padding(14).frame(width: 170, height: 170)
                .background(Color(white: 0.2)).clipShape(RoundedRectangle(cornerRadius: 22))
        }
        let view = NSHostingView(rootView: HStack(spacing: 12) { card(true); card(false) }.padding(12).environment(\.colorScheme, .dark))
        let size = NSSize(width: 376, height: 194)
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -3000, y: -3000), size: size),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = view
        window.orderFrontRegardless()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.5))
        guard let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: image)
        try? image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
}
