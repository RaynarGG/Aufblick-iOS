import AufblickCore
import SwiftUI

/// Asks how long, and says what it costs before the user commits: a break of the same length.
struct SessionPicker: View {
    let choices: [Int]
    let onStart: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var minutes: Int
    /// What the session is for. Stays while the picker is open, or the choices would jump away under a finger.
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
                VStack(spacing: 24) {
                    if let reach {
                        ReachedLabel(reach: reach).accessibilityIdentifier("reached")
                    }
                    LazyVGrid(columns: [column], spacing: 12) {
                        ForEach(choices, id: \.self) { choice in
                            ChoiceTile(title: minutesText(choice), isSelected: choice == minutes) { minutes = choice }
                        }
                    }
                    Text(.pickerBreakNote(
                        minutes: minutesText(minutes),
                        time: Date.now.addingTimeInterval(Double(minutes) * 120)
                            .formatted(date: .omitted, time: .shortened)))
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .padding()
            }
            .safeAreaInset(edge: .bottom) {
                PrimaryButton(.pickerStart(minutes: minutesText(minutes))) {
                    dismiss()
                    onStart(minutes)
                }
                .disabled(minutes == 0)
                .accessibilityIdentifier("confirmSession")
                .padding()
                // Large text doesn't fit the screen, and choices that scroll by shouldn't show around the button.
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

    /// Next to each other, or below each other where "15 min" needs the whole width.
    private var column: GridItem {
        dynamicTypeSize.isAccessibilitySize ? GridItem(.flexible()) : GridItem(.adaptive(minimum: 96), spacing: 12)
    }
}

#Preview {
    SessionPicker(choices: [2, 5, 10, 15, 30], preselected: 10) { _ in }
}
