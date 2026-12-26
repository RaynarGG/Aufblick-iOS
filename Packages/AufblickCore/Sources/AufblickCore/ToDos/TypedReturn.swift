import Foundation

/// Tells Return from a pasted list. In a field that can grow both arrive as a new line in the text, but
/// Return only means "done", wherever the cursor is.
public enum TypedReturn {
    /// The text someone submits with Return, or `nil` if they pasted more than one line.
    public static func text(from old: String, to new: String) -> String? {
        let lines = new.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
        guard lines.count == 2, old.hasSuffix(lines[1]) else { return nil }
        let beforeCursor = old.dropLast(lines[1].count)
        // Nothing but the new line was added. A selected word would be gone, so the old text counts.
        if beforeCursor.hasPrefix(lines[0]) { return old }
        // Right behind a word, the keyboard may have corrected it in the same step.
        guard let last = beforeCursor.last, !last.isWhitespace else { return nil }
        return lines[0] + lines[1]
    }
}
