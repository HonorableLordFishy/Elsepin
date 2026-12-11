import SwiftUI

/// One visible rule for pin, route and area names. The field is never shortened
/// while typing or pasting. The caption reports the count and turns to the
/// warning color only for a name the current rule will not save. An unchanged
/// older name over the cap stays valid and gets a neutral note.
struct NameLimitCaption: View {
    let text: String
    /// The stored name when this caption edits an existing item.
    var existing: String? = nil
    var showsCounter = true
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let count = NameLimit.count(text)
        let overLimit = count > NameLimit.maximumCharacters
        let keepsLegacyName = overLimit && NameLimit.acceptsSave(text, replacing: existing)
        Group {
            if overLimit {
                if keepsLegacyName {
                    Text("This older name has \(count) characters and stays the same.")
                        .foregroundStyle(.secondary)
                } else if let message = NameLimit.feedback(text) {
                    Text(message)
                        .foregroundStyle(ElsepinTheme.statusWarn)
                }
            } else if showsCounter {
                Text("\(count) / \(NameLimit.maximumCharacters) characters")
                    .foregroundStyle(.secondary)
            }
        }
        .font(typeSize.isAccessibilitySize ? .footnote : .caption)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("name.limit")
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let count = NameLimit.count(text)
        if count > NameLimit.maximumCharacters {
            if NameLimit.acceptsSave(text, replacing: existing) {
                return "This older name has \(count) characters and stays the same."
            }
            return "Name is too long. \(count) of \(NameLimit.maximumCharacters) characters."
        }
        return "\(count) of \(NameLimit.maximumCharacters) characters."
    }
}
