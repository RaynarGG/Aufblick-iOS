import AufblickCore
import SwiftUI

/// What someone would like to do once the session is over. Nobody has to answer: whoever ignores it decides later.
struct AfterwardsPicker: View {
    let offers: [Offer]
    /// `nil` means to decide later.
    @Binding var chosen: Offer?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(.afterwardsTitle)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(offers) { offer in
                    AfterwardsRow(title: offer.title, isChosen: offer == chosen) { chosen = offer }
                        .accessibilityIdentifier("afterwards")
                    Divider().padding(.leading, 16)
                }
                AfterwardsRow(title: String(localized: .afterwardsLater), isChosen: chosen == nil) { chosen = nil }
                    .accessibilityIdentifier("decideLater")
            }
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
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
    AfterwardsPicker(offers: [.idea(.tidyUp), .idea(.hum), .idea(.freshAir)], chosen: $chosen)
        .padding()
        .background(Color(.systemGroupedBackground))
}
