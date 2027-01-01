import AufblickCore
import SwiftUI

/// The free line below a list. Writing and Return is all it takes, and the keyboard stays for the next one.
struct AddField: View {
    let label: LocalizedStringResource
    /// For UI tests.
    let identifier: String
    let isFocused: FocusState<Bool>.Binding
    /// A suggestion that someone tapped. It stands in the field then, ready to be changed.
    @Binding var suggestion: String?
    let onAdd: (String) -> Void

    @State private var draft = ""

    init(
        _ label: LocalizedStringResource, identifier: String, isFocused: FocusState<Bool>.Binding,
        suggestion: Binding<String?> = .constant(nil), onAdd: @escaping (String) -> Void
    ) {
        self.label = label
        self.identifier = identifier
        self.isFocused = isFocused
        _suggestion = suggestion
        self.onAdd = onAdd
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "plus")
                .foregroundStyle(.tint)
                .frame(minWidth: 28)
                .accessibilityHidden(true)
            GrowingTextField(
                label: label, prompt: label, text: $draft, isFocused: isFocused, identifier: identifier,
                onSubmit: { isFocused.wrappedValue = save($0) },
                onLeave: leave)
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .contentShape(.rect)
        .onTapGesture { isFocused.wrappedValue = true }
        .onChange(of: suggestion) { old, new in
            guard let new else { return }
            // What someone wrote themselves isn't lost for it.
            if draft != old, !draft.isEmpty { save(draft) }
            suggestion = new
            draft = new
            isFocused.wrappedValue = true
        }
    }

    private func leave() {
        // While another row is being edited, this field is gone. The keyboard shouldn't come back together with it.
        if isFocused.wrappedValue { isFocused.wrappedValue = false }
        // Nobody wrote an untouched suggestion, and nobody said yes to it with Return.
        if draft == suggestion { draft = "" }
        save(draft)
    }

    /// Empties the field first, so nothing is added twice.
    /// - Returns: Whether there was something to save.
    @discardableResult
    private func save(_ text: String) -> Bool {
        draft = ""
        suggestion = nil
        guard !ToDoList.isBlank(text) else { return false }
        onAdd(text)
        return true
    }
}
