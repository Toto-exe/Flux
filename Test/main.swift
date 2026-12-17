import Foundation
let now = Calendar.current.date(bySettingHour: 14, minute: 0, second: 0, of: .now)!
for s in ["sto a casa e gioco", "gioco", "vado a giocare", "non gioco più", "torno alle 19", "esco", "togli il risparmio"] {
    switch Plan.read(s, now: now) {
    case .plan(let p): print(s, "->", p.kind)
    case let other: print(s, "->", other)
    }
}
for (nome, kind) in [("casa+gioco", Plan.Kind.home), ("esco+gioco", .out)] {
    let a = Advice.make(level: 55, plugged: false, plan: Plan.make(kind, now: now), gaming: true, now: now)
    print(nome, "->", a.title, "/", a.detail)
}
