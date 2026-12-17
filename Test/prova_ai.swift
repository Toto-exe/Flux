import Foundation

@main
struct T {
    static func main() async {
        let apps = ["Google Chrome: CPU 35%, non usata da 25 minuti", "Note: CPU 0%, non usata da 3 minuti",
                    "Anteprima: CPU 6%, non usata da 50 minuti", "Visual Studio Code: CPU 18%, non usata da 4 minuti"]
        let r = await Judge.decide(level: 40, saving: false, apps: apps)
        print(r.map { d in d.keys.sorted().map { "\($0 + 1)=\(d[$0]!)" }.joined(separator: " ") } ?? "nessuna risposta")
        // Rallentare un processo mio: deve rispondere 0.
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sleep"); p.arguments = ["20"]
        try! p.run()
        print("rallenta:", setpriority(PRIO_DARWIN_PROCESS, id_t(p.processIdentifier), PRIO_DARWIN_BG),
              "ripristina:", setpriority(PRIO_DARWIN_PROCESS, id_t(p.processIdentifier), 0))
        p.terminate()
    }
}
