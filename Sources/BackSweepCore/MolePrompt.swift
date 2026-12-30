/// What the command is waiting for, when the window can help to answer it.
public enum MolePrompt: Equatable, Sendable {
    /// "System caches need sudo. Enter continue, Space skip:"
    case systemCaches
    case password

    /// - Parameters:
    ///   - line: the line where the cursor is.
    ///   - hasTyped: whether the user has typed letters on that line. Mole takes them as the start of the password,
    ///     and from then on Space no longer skips.
    ///
    /// Hidden input alone does not mean a password. Mole also hides the answer to "Detach now? Enter confirm", and
    /// there Return says yes.
    public init?(line: String, hidesInput: Bool, hasTyped: Bool) {
        if line.contains("Enter continue"), line.contains("Space skip") {
            self = hasTyped ? .password : .systemCaches
        } else if hidesInput, line.contains("Password") {
            self = .password
        } else {
            return nil
        }
    }
}
