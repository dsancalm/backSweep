import Foundation

/// The two Mole commands the app exposes. A preview can only be built with `--dry-run`,
/// and the background runner only accepts previews, so it can never delete anything.
public enum MoleTask: String, CaseIterable, Sendable {
    case clean
    case optimize

    public var previewArguments: [String] { [rawValue, "--dry-run"] }
    public var liveArguments: [String] { [rawValue] }
}

public enum MoleEnvironment {
    /// Apps opened from Finder do not inherit the shell PATH, and Mole calls Homebrew and other tools itself.
    static let searchPath = [
        "/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin",
    ]

    public static func preview(base: [String: String] = ProcessInfo.processInfo.environment) -> [String: String] {
        var environment = common(base)
        environment["TERM"] = "dumb"
        environment["NO_COLOR"] = "1"
        return environment
    }

    public static func live(base: [String: String] = ProcessInfo.processInfo.environment) -> [String: String] {
        var environment = common(base)
        environment["TERM"] = "xterm-256color"
        environment["NO_COLOR"] = nil
        return environment
    }

    private static func common(_ base: [String: String]) -> [String: String] {
        var environment = base
        let inherited = (base["PATH"] ?? "").split(separator: ":").map(String.init)
        environment["PATH"] = (searchPath + inherited.filter { !searchPath.contains($0) }).joined(separator: ":")
        // Mole puts a time limit on its steps with `timeout` when it finds one, and that runs them in a group that no
        // signal to Mole reaches: a deletion would go on after stopping, cancelling or quitting. This is what Mole
        // passes to its own children to choose the other way it has, which ends the step together with Mole.
        environment["MO_TIMEOUT_INITIALIZED"] = "1"
        environment["MO_TIMEOUT_BIN"] = ""
        environment["MO_TIMEOUT_PERL_BIN"] = "/usr/bin/perl"
        return environment
    }
}
