import Foundation

/// Finds the `mo` executable the user already has installed.
public struct MoleLocator: Sendable {
    public static let defaultDirectories = ["/opt/homebrew/bin", "/usr/local/bin"]
    public static let installCommand = "brew install mole"

    private let directories: [String]

    public init(directories: [String] = MoleLocator.defaultDirectories) {
        self.directories = directories
    }

    public func locate() -> URL? {
        directories
            .map { URL(fileURLWithPath: $0).appendingPathComponent("mo") }
            .first(where: isExecutableFile)
    }

    private func isExecutableFile(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
            && !isDirectory.boolValue
            && FileManager.default.isExecutableFile(atPath: url.path)
    }
}
