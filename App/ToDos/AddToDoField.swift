import AufblickCore
import SwiftUI

/// The free line below the list. Writing and Return is all it takes.
struct AddToDoField: View {
    let prompt: LocalizedStringResource
    let isFocused: FocusState<Bool>.Binding
    /// Keeps the keyboard up, so several to-dos can be written in a row.
    var staysOpen = false
    let onAdd: (String) -> Void

    @State private var draft = ""

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "plus")
                .foregroundStyle(.tint)
                .frame(minWidth: 28)
                .accessibilityHidden(true)
            GrowingTextField(
                label: .todosAdd, prompt: prompt, text: $draft, isFocused: isFocused, identifier: "addToDo",
                onSubmit: { isFocused.wrappedValue = save($0) && staysOpen },
                onLeave: leave)
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .contentShape(.rect)
        .onTapGesture { isFocused.wrappedValue = true }
    }

    private func leave() {
        // On Today another field can take its place. The keyboard shouldn't move on to that one.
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
