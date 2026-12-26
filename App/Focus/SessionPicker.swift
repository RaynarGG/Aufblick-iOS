import SwiftUI

/// Asks how long, and says what it costs before the user commits: a break of the same length.
struct SessionPicker: View {
    let choices: [Int]
    let onStart: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var minutes: Int

    init(choices: [Int], preselected: Int, onStart: @escaping (Int) -> Void) {
        self.choices = choices
        self.onStart = onStart
        _minutes = State(initialValue: choices.contains(preselected) ? preselected : choices.first ?? 0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 12) {
                        ForEach(choices, id: \.self, content: choice)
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
            }
            .navigationTitle(Text(.pickerTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.pickerCancel) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        // The translucent default lets the orange button behind it shine through the choices.
        .presentationBackground(Color(.systemGroupedBackground))
    }

    private func choice(_ value: Int) -> some View {
        let isSelected = value == minutes
        return Button { minutes = value } label: {
            Text(minutesText(value))
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .foregroundStyle(isSelected ? Theme.onBrand : .primary)
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(
                    isSelected ? Theme.brand : Color(.secondarySystemFill),
                    in: .rect(cornerRadius: 16))
                .overlay(alignment: .topTrailing) {
                    // Selection is never shown by color alone.
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.footnote)
                            .foregroundStyle(Theme.onBrand)
                            .padding(6)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    SessionPicker(choices: [2, 5, 10, 15, 30], preselected: 10) { _ in }
}
