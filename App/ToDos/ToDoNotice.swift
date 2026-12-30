import SwiftUI

/// Says what is wrong with the list, instead of leaving someone to wonder where their to-dos are.
struct ToDoNotice: View {
    let trouble: ToDoTrouble

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // The text is the same view at every size, with or without the icon. A `Label` in a list isn't: iOS wraps it around the
        // icon, and Apple's audit then calls complete text clipped or its size fixed.
        HStack(spacing: 12) {
            // As with the interests: the icon is just decoration, and large text needs the room.
            if !dynamicTypeSize.isAccessibilitySize {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(.tint).accessibilityHidden(true)
            }
            text
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("toDoNotice")
        }
        .font(.subheadline)
    }

    private var text: Text {
        switch trouble {
        case .unreadable: Text(.todosUnreadable)
        case .notSaved: Text(.todosNotSaved)
        }
    }
}
