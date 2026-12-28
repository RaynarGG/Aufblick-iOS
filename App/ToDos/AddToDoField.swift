import AufblickCore
import SwiftUI

/// The free line below the list. Writing and Return is all it takes, and the keyboard stays for the next one.
struct AddToDoField: View {
    let isFocused: FocusState<Bool>.Binding
    let onAdd: (String) -> Void

    @State private var draft = ""

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "plus")
                .foregroundStyle(.tint)
                .frame(minWidth: 28)
                .accessibilityHidden(true)
            GrowingTextField(
                label: .todosAdd, prompt: .todosAdd, text: $draft, isFocused: isFocused, identifier: "addToDo",
                onSubmit: { isFocused.wrappedValue = save($0) },
                onLeave: leave)
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .contentShape(.rect)
        .onTapGesture { isFocused.wrappedValue = true }
    }

    private func leave() {
        // While another to-do is being edited, this field is gone. The keyboard shouldn't come back together with it.
        if isFocused.wrappedValue { isFocused.wrappedValue = false }
        save(draft)
    }

    /// Empties the field first, so nothing is added twice.
    /// - Returns: Whether there was something to save.
    @discardableResult
    private func save(_ text: String) -> Bool {
        draft = ""
        guard !ToDoList.isBlank(text) else { return false }
        onAdd(text)
        return true
    }
}
