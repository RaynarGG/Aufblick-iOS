import SwiftUI

/// Says what is gone, and brings it back with one tap. It stays until the user moves on, because nobody should have to
/// hurry.
struct UndoRow: View {
    let text: LocalizedStringResource
    /// For UI tests.
    let identifier: String
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ text: LocalizedStringResource, identifier: String, action: @escaping () -> Void) {
        self.text = text
        self.identifier = identifier
        self.action = action
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout())
        layout {
            Text(text)
                .foregroundStyle(Theme.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: action) {
                Text(.todosUndo)
                    .fontWeight(.semibold)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }
            .accessibilityIdentifier(identifier)
        }
    }
}

#Preview { UndoRow(.ideasHidden, identifier: "undo") {}.padding() }
