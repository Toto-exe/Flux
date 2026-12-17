import Foundation

// Si prova con: swiftc App/Stuck.swift Test/prova_sistema.swift -o /tmp/prova && /tmp/prova
@main
struct ProvaSistema {
    static func main() {
        var stuck = Stuck()
        let siri = (pid: pid_t(10), cpu: 99.0,
                    path: "/System/Library/PrivateFrameworks/VoiceShortcuts.framework/Support/siriactionsd")
        let photos = (pid: pid_t(11), cpu: 80.0, path: "/System/Library/PrivateFrameworks/MediaAnalysis.framework/mediaanalysisd")
        let fake = (pid: pid_t(12), cpu: 99.0, path: "/Users/x/siriactionsd")
        let other = (pid: pid_t(13), cpu: 99.0, path: "/System/Library/CoreServices/WindowServer")
        let start = Date.now
        func at(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }
        let all = [siri, photos, fake, other]
        precondition(stuck.check(all, now: at(0)).isEmpty)
        precondition(stuck.check(all, now: at(2)).isEmpty)
        precondition(stuck.check(all, now: at(4)) == [.init(pid: 10, name: "siriactionsd", restart: true),
                                                      .init(pid: 11, name: "mediaanalysisd", restart: false)])
        // Entro un'ora non ci riprovo.
        for m in stride(from: 6.0, to: 30, by: 2) { precondition(stuck.check(all, now: at(m)).isEmpty) }
        // Un picco breve non conta.
        var other2 = Stuck()
        precondition(other2.check([siri], now: at(0)).isEmpty)
        precondition(other2.check([], now: at(2)).isEmpty)
        precondition(other2.check([siri], now: at(4)).isEmpty)
        print("OK processi di sistema")
    }
}
