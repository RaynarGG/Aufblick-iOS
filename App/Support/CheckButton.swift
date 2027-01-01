import SwiftUI

/// The circle in front of a to-do or a habit. As wide as an idea's icon, but with room for a finger.
struct CheckButton: View {
    let title: String
    let isDone: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                .imageScale(.large)
                .foregroundStyle(isDone ? AnyShapeStyle(.tint) : AnyShapeStyle(Theme.secondaryText))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -8)
        .accessibilityLabel(Text(label))
    }

    private var label: LocalizedStringResource {
        isDone ? .todosUncheck(toDo: title) : .todosCheck(toDo: title)
    }
}
