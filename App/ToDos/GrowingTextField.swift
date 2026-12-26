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
    let onSubmit: () -> Void

    var body: some View {
        measure
            .foregroundStyle(text.isEmpty ? Theme.secondaryText : .clear)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityHidden(true)
            .overlay(alignment: .topLeading) { field }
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
            .onSubmit(onSubmit)
            .onChange(of: text) {
                // In a field that can grow, Return writes a new line instead of submitting.
                if text.contains(where: \.isNewline) { onSubmit() }
            }
            .accessibilityIdentifier(identifier)
    }
}
