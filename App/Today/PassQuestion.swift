import AufblickCore
import SwiftUI

/// Asks before today's only emergency pass is gone. Not a dialog from the system, because its buttons can't show how long
/// the moment to think still takes.
struct PassQuestion: View {
    let wait: Wait
    /// Other things to do, for the button.
    let ideas: [IdeaID]
    /// Also has to close the question.
    let onOpen: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var textHeight: CGFloat = 120
    @State private var buttonsHeight: CGFloat = 140

    private var minutes: String { minutesText(SessionRules.emergencyPassMinutes) }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text(.emergencyConfirmTitle)
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Text(.emergencyConfirmMessage(minutes: minutes))
                    .accessibilityIdentifier("passMessage")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal)
            .padding(.top, dynamicTypeSize.isAccessibilitySize ? 20 : 32)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { textHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        // On a small iPhone with large text, the buttons can cover the last line without cutting it.
        .scrollIndicatorsFlash(onAppear: true)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                WaitingButton(.emergencyConfirmAction(minutes: minutes), wait: wait, ideas: ideas, action: onOpen)
                    .accessibilityIdentifier("confirmPass")
                QuietButton(.pickerCancel) { dismiss() }
            }
            .padding(.horizontal)
            .padding(.top, 24)
            .padding(.bottom, 8)
            // Text that scrolls by shouldn't show around the buttons.
            .background(Color(.systemGroupedBackground))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { buttonsHeight = $0 }
        }
        // Just as high as the question, and it can be pulled up like the other one. Large text gets the whole screen and
        // scrolls above the buttons.
        .presentationDetents(
            dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(textHeight + buttonsHeight), .large])
        .presentationBackground(Color(.systemGroupedBackground))
    }
}

#Preview {
    PassQuestion(wait: Wait(for: .emergencyPass), ideas: [.goToSleep, .hum, .inventPizza]) {}
}
