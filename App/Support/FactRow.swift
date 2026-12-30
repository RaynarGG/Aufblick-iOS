import SwiftUI

/// Something to know, with a title that says the main thing.
struct Fact: Identifiable {
    let symbol: String
    let title: LocalizedStringResource
    let text: LocalizedStringResource

    var id: String { symbol }
}

struct FactRow: View {
    let fact: Fact

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric private var iconWidth = 28

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            // Just decoration, and at the largest sizes the text needs the room.
            if !dynamicTypeSize.isAccessibilitySize {
                Image(systemName: fact.symbol)
                    .foregroundStyle(.tint)
                    .frame(width: iconWidth)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(fact.title).font(.headline)
                Text(fact.text)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
