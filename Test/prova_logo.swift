import SwiftUI

// Disegna l'icona che macOS mostra e le tre forme usate nell'app.
MainActor.assumeIsolated {
let marks = ImageRenderer(content: HStack(spacing: 30) {
    Image(nsImage: NSWorkspace.shared.icon(forFile: NSHomeDirectory() + "/Applications/Flux.app"))
        .resizable().frame(width: 128, height: 128)
    ForEach(Mark.allCases) { m in LogoShape(mark: m).fill(.black).frame(width: 96, height: 96) }
    ForEach(Mark.allCases) { m in LogoShape(mark: m).fill(.orange).frame(width: 18, height: 18) }
}.padding(30).background(.white))
    marks.scale = 2
    let data = NSBitmapImageRep(cgImage: marks.cgImage!).representation(using: .png, properties: [:])!
    try! data.write(to: URL(fileURLWithPath: "build/icona/forme.png"))
}
