import AufblickCore
import SwiftUI

/// Asks before today's only emergency pass is gone.
struct PassQuestion: View {
    let wait: Wait
    /// Also has to close the question.
    let onOpen: () -> Void

    var body: some View {
        let minutes = minutesText(SessionRules.emergencyPassMinutes)
        OpenQuestion(
            title: .emergencyConfirmTitle, message: .emergencyConfirmMessage(minutes: minutes),
            action: .emergencyConfirmAction(minutes: minutes), name: "confirmPass", wait: wait, onOpen: onOpen)
    }
}

/// With Reminders, there's nothing to choose on the way into the apps. It says when the next one comes.
struct ReminderQuestion: View {
    let minutes: Int
    let reach: Reach?
    let wait: Wait
    /// Also has to close the question.
    let onOpen: () -> Void

    var body: some View {
        OpenQuestion(
            title: .reminderQuestionTitle, message: .reminderQuestionMessage(minutes: minutesText(minutes)),
            action: .shieldReadyOpen(minutes: minutesText(minutes)), name: "confirmReminder", reach: reach, wait: wait,
            onOpen: onOpen)
    }
}

/// A question with one answer that opens the apps. Not a dialog from the system, because its buttons can't wait for the moment
/// to think.
private struct OpenQuestion: View {
    let title: LocalizedStringResource
    let message: LocalizedStringResource
    let action: LocalizedStringResource
    /// Of the button, for UI tests.
    let name: String
    let wait: Wait
    let onOpen: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var textHeight: CGFloat = 120
    @State private var buttonsHeight: CGFloat = 140

    /// What someone reached for. Stays while the question is open, or the text would jump away.
    @State private var reach: Reach?

    init(
        title: LocalizedStringResource, message: LocalizedStringResource, action: LocalizedStringResource, name: String,
        reach: Reach? = nil, wait: Wait, onOpen: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.action = action
        self.name = name
        self.wait = wait
        self.onOpen = onOpen
        _reach = State(initialValue: reach)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text(title)
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                if let reach { ReachedLabel(reach: reach).accessibilityIdentifier("reached") }
                Text(message)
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
                WaitingButton(action, wait: wait, action: onOpen)
                    .accessibilityIdentifier(name)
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

#Preview("Pass") { PassQuestion(wait: Wait(for: .emergencyPass)) {} }
#Preview("Reminder") { ReminderQuestion(minutes: 10, reach: nil, wait: Wait(for: .reminder)) {} }
