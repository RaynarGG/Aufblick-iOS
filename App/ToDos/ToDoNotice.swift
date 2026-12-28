import SwiftUI

/// Says what is wrong with the list, instead of leaving someone to wonder where their to-dos are.
struct ToDoNotice: View {
    let trouble: ToDoTrouble

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                text // As with the interests: the icon is just decoration, and here the text needs the room.
            } else {
                Label { text } icon: {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(.tint).accessibilityHidden(true)
                }
            }
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("toDoNotice")
    }

    private var text: Text {
        switch trouble {
        case .unreadable: Text(.todosUnreadable)
        case .notSaved: Text(.todosNotSaved)
        }
    }
}
