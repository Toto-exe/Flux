// Le frasi seguono l'utilizzo:
// swiftc -parse-as-library Shared/*.swift Test/prova_frasi.swift -o /tmp/prova_frasi && /tmp/prova_frasi
import Foundation
@main struct Prova {
    static func main() {
        let usage = Usage(drain: 20, app: "Safari")
        let apps = [Memory.App(name: "Safari", seconds: 7200, last: .now)]
        let p = Advice.habits(plugged: false, usage: usage, now: .now, apps: apps, average: 10, last: "Anteprima")
        precondition(p == ["Safari è tra le più usate", "Consumi più del solito", "Ho chiuso Anteprima per te"], "\(p)")
        let start = Date(timeIntervalSince1970: 1_797_500_000)
        let seen = Set((0..<6).map {
            Advice.make(level: 65, plugged: false, plan: nil, usage: usage, now: start.addingTimeInterval(Double($0) * 300)).detail
        })
        precondition(seen.count > 1, "\(seen)")
        print("OK", seen.sorted())
    }
}
