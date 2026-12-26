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
                onSubmit: submit)
        }
        .onChange(of: isFocused.wrappedValue) { _, hasFocus in
            // Whoever taps somewhere else keeps what they wrote.
            if !hasFocus { save() }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .contentShape(.rect)
        .onTapGesture { isFocused.wrappedValue = true }
    }

    private func submit() {
        isFocused.wrappedValue = save() && staysOpen
    }

    /// - Returns: Whether there was something to save.
    @discardableResult
    private func save() -> Bool {
        let text = draft
        draft = ""
        guard text.contains(where: { !$0.isWhitespace }) else { return false }
        onAdd(text)
        return true
    }
}
