import SwiftUI

/// Why a list only exists in memory for now.
enum ListTrouble {
    /// It's still there but can't be opened, so nothing may be written over it.
    case unreadable
    case notSaved
}

/// Says what is wrong with a list, instead of leaving someone to wonder where everything is.
struct ListNotice: View {
    let text: LocalizedStringResource
    /// For UI tests.
    let identifier: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ text: LocalizedStringResource, identifier: String) {
        self.text = text
        self.identifier = identifier
    }

    var body: some View {
        // The text is the same view at every size, with or without the icon. A `Label` in a list isn't: iOS wraps it around the
        // icon, and Apple's audit then calls complete text clipped or its size fixed.
        HStack(spacing: 12) {
            // As with the interests: the icon is just decoration, and large text needs the room.
            if !dynamicTypeSize.isAccessibilitySize {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(.tint).accessibilityHidden(true)
            }
            Text(text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier(identifier)
        }
        .font(.subheadline)
    }
}
