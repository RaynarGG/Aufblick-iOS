import SwiftUI

/// Says what is wrong with the list, instead of leaving someone to wonder where their to-dos are.
struct ToDoNotice: View {
    let trouble: ToDoTrouble

    var body: some View {
        Label {
            switch trouble {
            case .unreadable: Text(.todosUnreadable)
            case .notSaved: Text(.todosNotSaved)
            }
        } icon: {
            Image(systemName: "exclamationmark.triangle").foregroundStyle(.tint)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("toDoNotice")
    }
}
