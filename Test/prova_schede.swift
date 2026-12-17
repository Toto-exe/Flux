// Regole di pertinenza e script (non apre né chiude niente):
// swiftc -parse-as-library App/Relevance.swift Test/prova_schede.swift -o /tmp/prova_schede && /tmp/prova_schede
import Foundation
@main struct Prova {
    static func main() {
        let recent = [(url: "https://developer.apple.com/documentation/swiftui", title: "SwiftUI Documentation")]
        precondition(Relevance.related(url: "https://developer.apple.com/xcode", title: "Xcode", recent: recent))
        precondition(Relevance.related(url: "https://example.org/a", title: "Guida SwiftUI", recent: recent))
        precondition(!Relevance.related(url: "https://example.org/ricette", title: "Ricetta carbonara", recent: recent))
        precondition(Relevance.delicate("https://docs.google.com/document/d/1") && Relevance.delicate("brave://newtab"))
        precondition(!Relevance.delicate("https://example.org/ricette"))
        let s = Relevance.Switch(a: "a", b: "b", date: .now)
        precondition(Relevance.together("b", "a", in: [s, s, s]) && !Relevance.together("c", "a", in: [s, s, s]))
        precondition(Relevance.present(quiet: 10) && !Relevance.present(quiet: 600))
        print("OK")
    }
}
