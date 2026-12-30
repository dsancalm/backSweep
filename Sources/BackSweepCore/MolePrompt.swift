/// Questions Mole asks in the terminal that the window can answer with a button.
public enum MolePrompt {
    /// "System caches need sudo. Enter continue, Space skip:"
    public static func offersSkip(_ line: String) -> Bool {
        line.contains("Enter continue") && line.contains("Space skip")
    }
}
