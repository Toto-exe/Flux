// Prova la scelta oraria dell'AI con app inventate (non chiude niente):
// swiftc -parse-as-library App/Judge.swift Test/prova_ai.swift -o /tmp/prova_ai && /tmp/prova_ai
@main struct Prova {
    static func main() async {
        let apps = [
            Judge.App(name: "Anteprima", idle: 190, used: 4, cpu: 0),
            Judge.App(name: "Safari", idle: 65, used: 2400, cpu: 0),
            Judge.App(name: "Foto", idle: 320, used: 12, cpu: 7),
            Judge.App(name: "Visual Studio Code", idle: 70, used: 1800, cpu: 1),
            Judge.App(name: "Mappe", idle: 140, used: 3, cpu: 0),
        ]
        for giro in 1...3 {
            guard let chosen = await Judge.close(apps) else { return print("AI non disponibile") }
            print("giro \(giro), da chiudere:", chosen.sorted().map { apps[$0].name })
        }
    }
}
