import SwiftUI

/// Disegna il resoconto con dati di esempio e controlla i consigli.
@main
struct Prova {
    @MainActor static func main() {
        _ = NSApplication.shared
        var data = ReportData()
        let start = Date.now.addingTimeInterval(-20 * 3600)
        var level = 46
        for step in 0..<240 {
            let plugged = (60..<150).contains(step)
            level = max(12, min(100, level + (plugged ? 1 : (step % 2 == 0 ? -1 : 0))))
            data.add(level: level, plugged: plugged, at: start.addingTimeInterval(Double(step) * 300))
        }
        data.apps = ["Google Chrome": 9000, "Visual Studio Code": 5200, "Claude": 2600, "Spotify": 900,
                     "Processi di sistema": 1800, "Note": 120, "Anteprima": 80]
        data.saved = 1500
        data.closed = ["Ollama", "Roblox"]
        for tip in data.tips { print(tip.text) }
        print("usata oggi:", data.used, "recuperata:", ReportData.percent(data.saved))

        let view = ReportContent(data: data, drainPerHour: 10)
            .frame(width: 420).padding(20)
            .background(Color(nsColor: .windowBackgroundColor))
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        if let tiff = renderer.nsImage?.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
        }
    }
}
