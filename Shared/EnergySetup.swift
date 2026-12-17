import Foundation

/// Lo script che installa il permesso: autorizza solo i comandi pmset elencati.
enum EnergySetup {
    static func script(user: String, screen: Int?, nap: Int?) -> String? {
        guard user.range(of: "^[A-Za-z0-9._-]+$", options: .regularExpression) != nil, user != "root" else { return nil }
        var allowed = ["b", "c"].flatMap { source in (0...2).map { "-\(source) powermode \($0)" } }
        if let screen { allowed += ["-b displaysleep 3", "-b displaysleep \(screen)"] }
        if let nap { allowed += ["-b powernap 0", "-b powernap \(nap)"] }
        let rules = allowed.map { "'\(user) ALL=(root) NOPASSWD: /usr/bin/pmset \($0)'" }.joined(separator: " ")
        return "T=$(/usr/bin/mktemp) || exit 1; /usr/bin/printf '%s\\n' \(rules) > \"$T\"; "
            + "/usr/sbin/visudo -cf \"$T\" && /usr/bin/install -o root -g wheel -m 440 \"$T\" /etc/sudoers.d/batteriasana; "
            + "R=$?; /bin/rm -f \"$T\"; exit $R"
    }
}
