import AufblickCore
import SwiftUI

/// What someone would like to do once the session is over. Nobody has to answer: whoever ignores it decides later.
///
/// The offers appear one after the other while the start button waits, so there's something to read and picture. Their room is there
/// from the start, or the other rows would jump away under a finger.
struct AfterwardsPicker: View {
    let offers: [Offer]
    let wait: Wait
    /// `nil` means to decide later.
    @Binding var chosen: Offer?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Whoever listens can't see that more is to come, so all offers are there at once.
    @Environment(\.accessibilityVoiceOverEnabled) private var isSpoken
    /// Only makes the rows draw again. Which ones are there always comes from the clock that the wait runs on.
    @State private var redraws = 0

    var body: some View {
        let _ = redraws
        let shown = isSpoken ? offers.count : wait.rowsShown(at: .now, of: offers.count)
        VStack(alignment: .leading, spacing: 8) {
            Text(.afterwardsTitle)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(offers.enumerated()), id: \.element.id) { index, offer in
                    let isThere = index < shown
                    VStack(spacing: 0) {
                        AfterwardsRow(title: offer.title, isChosen: offer == chosen) { chosen = offer }
                            .accessibilityIdentifier("afterwards")
                        Divider().padding(.leading, 16)
                    }
                    .opacity(isThere ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: isThere)
                    .allowsHitTesting(isThere)
                    .accessibilityHidden(!isThere)
                }
                AfterwardsRow(title: String(localized: .afterwardsLater), isChosen: chosen == nil) { chosen = nil }
                    .accessibilityIdentifier("decideLater")
            }
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        }
        .task(id: wait) { await run() }
    }

    private func run() async {
        // One may have been due while nobody drew the rows.
        redraws += 1
        while let next = wait.nextRow(after: .now, of: offers.count) {
            do { try await Task.sleep(until: next, clock: .continuous) } catch { return }
            redraws += 1
        }
    }
}

/// Like a row in the system's lists, where only the checkmark shows what is chosen. The text never moves for it.
private struct AfterwardsRow: View {
    let title: String
    let isChosen: Bool
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(title)
                    // A very long to-do would push the other answers off the screen.
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "checkmark")
                    .fontWeight(.semibold)
                    .foregroundStyle(.tint)
                    .opacity(isChosen ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

#Preview {
    @Previewable @State var chosen: Offer?
    AfterwardsPicker(offers: [.idea(.tidyUp), .idea(.hum), .idea(.freshAir)], wait: Wait(for: .session), chosen: $chosen)
        .padding()
        .background(Color(.systemGroupedBackground))
}
