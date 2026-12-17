import AppKit

// Si prova con: swiftc App/KeepList.swift Test/prova_lista.swift -o /tmp/prova && /tmp/prova
@main
struct ProvaLista {
    static func main() {
        let installed: Set = ["com.spotify.client", "net.whatsapp.WhatsApp", "eu.exelban.Stats"]
        let old = ["com.spotify.client": true, "com.apple.systempreferences": false]
        let list = KeepList.first(old: old) { installed.contains($0) }
        // Spotify l'avevo spento: resta fuori. Impostazioni l'avevo scelta: resta dentro.
        precondition(list == ["net.whatsapp.WhatsApp", "eu.exelban.Stats", "com.apple.systempreferences"])
        precondition(KeepList.contains(list, "eu.exelban.stats"))
        precondition(!KeepList.contains(list, "com.spotify.client"))
        print("OK lista")
    }
}
