import AufblickCore
import SwiftUI

/// Asks how long, and says what it costs before the user commits: a break of the same length.
struct SessionPicker: View {
    let choices: [Int]
    /// Also has to close the picker. `dismiss` would look like a decision against the session.
    let onStart: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var minutes: Int
    /// What someone reached for, although a session opens all their apps. Stays while the picker is open, or the
    /// choices would jump away under a finger.
    @State private var reach: Reach?

    init(choices: [Int], preselected: Int, reach: Reach? = nil, onStart: @escaping (Int) -> Void) {
        self.choices = choices
        _reach = State(initialValue: reach)
        self.onStart = onStart
        _minutes = State(initialValue: choices.contains(preselected) ? preselected : choices.first ?? 0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // With large text the lengths come first, or the chosen one would be out of sight.
                    if !dynamicTypeSize.isAccessibilitySize { reached }
                    lengths
                    if dynamicTypeSize.isAccessibilitySize { reached }
                }
                .padding()
            }
            .safeAreaInset(edge: .bottom) {
                // What it costs stays next to the button, however little fits the screen.
                VStack(spacing: 12) {
                    note(.pickerBreakNote(
                        minutes: minutesText(minutes),
                        time: Date.now.addingTimeInterval(Double(minutes) * 120)
                            .formatted(date: .omitted, time: .shortened)))
                        .accessibilityIdentifier("breakNote")
                    PrimaryButton(.pickerStart(minutes: minutesText(minutes))) { onStart(minutes) }
                        .disabled(minutes == 0)
                        .accessibilityIdentifier("confirmSession")
                }
                .frame(maxWidth: .infinity)
                .padding()
                // Choices that scroll by shouldn't show around the button.
                .background(Color(.systemGroupedBackground))
            }
            .navigationTitle(Text(.pickerTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.pickerCancel) { dismiss() }
                }
            }
        }
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        // The translucent default lets the orange button behind it shine through the choices.
        .presentationBackground(Color(.systemGroupedBackground))
    }

    @ViewBuilder
    private var reached: some View {
        if let reach {
            VStack(spacing: 4) {
                ReachedLabel(reach: reach).accessibilityIdentifier("reached")
                note(.pickerOpensAll)
            }
        }
    }

    private func note(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(Theme.secondaryText)
            .multilineTextAlignment(.center)
    }

    /// Next to each other, or below each other where "15 min" needs the whole width. Not in a lazy grid, because that
    /// one may drop a length that is out of sight, also for VoiceOver.
    private var lengths: some View {
        let columns = dynamicTypeSize.isAccessibilitySize ? 1 : 3
        return Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            ForEach(Array(stride(from: 0, to: choices.count, by: columns)), id: \.self) { start in
                GridRow {
                    ForEach(choices[start...].prefix(columns), id: \.self) { choice in
                        ChoiceTile(title: minutesText(choice), isSelected: choice == minutes) { minutes = choice }
                    }
                }
            }
        }
    }
}

#Preview {
    SessionPicker(choices: [2, 5, 10, 15, 30], preselected: 10) { _ in }
}
