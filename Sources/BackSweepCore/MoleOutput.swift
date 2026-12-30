import Foundation

/// Helpers for the text format that `mo` prints when its output is a pipe.
enum MoleOutput {
    /// Name of a section or task heading: "➤ Browsers".
    static func heading(in line: String) -> String? {
        guard line.hasPrefix("➤ ") else { return nil }
        return String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
    }

    static func stripANSI(_ line: String) -> String {
        line.replacingOccurrences(of: "\u{1B}\\[[0-9;?]*[A-Za-z]", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\r", with: "")
    }

    /// Last size in the text. Mole counts in decimal units: "817B", "12KB", "3.4MB", "1.25GB".
    static func lastSize(in text: String) -> Int64? {
        let range = NSRange(text.startIndex..., in: text)
        guard let match = sizeExpression.matches(in: text, range: range).last,
            let number = Range(match.range(at: 1), in: text).flatMap({ Double(text[$0]) }),
            let unit = Range(match.range(at: 2), in: text).flatMap({ units[String(text[$0])] })
        else { return nil }
        return Int64(exactly: (number * unit).rounded())
    }

    static func firstInteger(in text: String) -> Int? {
        text.split(whereSeparator: { !$0.isNumber }).first.flatMap { Int($0) }
    }

    private static let units: [String: Double] = ["B": 1, "KB": 1e3, "MB": 1e6, "GB": 1e9, "TB": 1e12]
    // The pattern is a constant, so it cannot fail at run time.
    private static let sizeExpression = try! NSRegularExpression(
        pattern: "(?<![\\w.])([0-9]+(?:\\.[0-9]+)?)(B|KB|MB|GB|TB)(?![A-Za-z0-9])")
}
