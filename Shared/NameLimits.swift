import Foundation

/// One user-facing cap for names that people create or explicitly rename.
///
/// It counts Swift `Character` values, so a family emoji, a flag, a skin-tone
/// sequence and a combined accent each count once. Input is trimmed on save.
/// Nothing here shortens a grapheme: over-limit input is reported, never saved
/// in a clipped form.
///
/// Stored-data compatibility is separate and wider (120 characters in the
/// backup, area and trip readers). A legacy name over the new cap stays valid
/// until its owner explicitly replaces it.
enum NameLimit {
    static let maximumCharacters = 60

    enum Verdict: Equatable {
        case empty
        case accepted(count: Int)
        case tooLong(count: Int)

        var isAccepted: Bool {
            if case .accepted = self { return true }
            return false
        }
        var isTooLong: Bool {
            if case .tooLong = self { return true }
            return false
        }
    }

    static func normalized(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func count(_ text: String) -> Int {
        normalized(text).count
    }

    static func check(_ text: String) -> Verdict {
        let value = normalized(text)
        guard !value.isEmpty else { return .empty }
        return value.count <= maximumCharacters
            ? .accepted(count: value.count)
            : .tooLong(count: value.count)
    }

    /// New names must be non-empty and within the cap.
    static func acceptsNewName(_ text: String) -> Bool {
        check(text).isAccepted
    }

    /// An unchanged legacy name is allowed in full. An explicit replacement
    /// must satisfy the current cap.
    static func acceptsSave(_ text: String, replacing existing: String?) -> Bool {
        let value = normalized(text)
        guard !value.isEmpty else { return false }
        if let existing, value == normalized(existing) { return true }
        return value.count <= maximumCharacters
    }

    /// Nil when the current text has no length problem.
    static func feedback(_ text: String) -> String? {
        let value = normalized(text)
        guard value.count > maximumCharacters else { return nil }
        return "Use up to \(maximumCharacters) characters. This name has \(value.count)."
    }

    /// Help copy for a field or alert. Nil when the text is accepted, including
    /// an unchanged older name over the cap, or when it is blank.
    static func blockingFeedback(_ text: String, replacing existing: String?) -> String? {
        acceptsSave(text, replacing: existing) ? nil : feedback(text)
    }

    static func counter(_ text: String) -> String {
        "\(normalized(text).count) / \(maximumCharacters)"
    }

    static let tooLongMessage = "Use up to \(maximumCharacters) characters for this name."
}
