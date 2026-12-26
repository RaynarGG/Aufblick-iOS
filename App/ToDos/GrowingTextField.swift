import AufblickCore
import SwiftUI

/// A text field that grows with its text, so nothing gets cut off at the largest text sizes.
///
/// The text underneath sets its size and baseline. The system's own growing field has no baseline to line
/// an icon up with, cuts off a long prompt and keeps its old height when the text size changes.
struct GrowingTextField: View {
    let label: LocalizedStringResource
    var prompt: LocalizedStringResource?
    @Binding var text: String
    let isFocused: FocusState<Bool>.Binding
    let identifier: String
    /// Gets the text someone finished with Return, or the lines they pasted.
    let onSubmit: (String) -> Void
    /// Writing ended in another way: with a tap somewhere else, because the field is gone or because the app
    /// is. Nobody should lose what they wrote, so this is the place to save it. Can come more than once.
    let onLeave: () -> Void

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        measure
            .foregroundStyle(text.isEmpty ? Theme.secondaryText : .clear)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityHidden(true)
            .overlay(alignment: .topLeading) { field }
            .onChange(of: isFocused.wrappedValue) { _, hasFocus in
                if !hasFocus { onLeave() }
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .background else { return }
                isFocused.wrappedValue = false
                onLeave()
            }
            .onDisappear(perform: onLeave)
    }

    private var measure: Text {
        if !text.isEmpty { return Text(verbatim: text) }
        if let prompt { return Text(prompt) }
        return Text(verbatim: " ")
    }

    private var field: some View {
        TextField(text: $text, prompt: Text(verbatim: " "), axis: .vertical) { Text(label) }
            .focused(isFocused)
            .submitLabel(.done)
            .onSubmit { onSubmit(text) }
            .onChange(of: text) { old, new in
                // In a field that can grow, Return writes a new line instead of submitting.
                guard new.contains(where: \.isNewline) else { return }
                let typed = TypedReturn.text(from: old, to: new)
                if let typed { text = typed }
                onSubmit(typed ?? new)
            }
            .accessibilityIdentifier(identifier)
    }
}
