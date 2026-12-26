import AufblickCore
import SwiftUI

/// The circle in front of a to-do. As wide as an idea's icon, but with room for a finger.
struct CheckButton: View {
    let toDo: ToDo
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: toDo.isDone ? "checkmark.circle.fill" : "circle")
                .imageScale(.large)
                .foregroundStyle(toDo.isDone ? AnyShapeStyle(.tint) : AnyShapeStyle(Theme.secondaryText))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -8)
        .accessibilityLabel(Text(label))
    }

    private var label: LocalizedStringResource {
        toDo.isDone ? .todosUncheck(toDo: toDo.text) : .todosCheck(toDo: toDo.text)
    }
}
