import AufblickCore
import SwiftUI

/// A few facts to look up, each with a title that says the main thing.
struct InfoPage: View {
    private struct Fact: Identifiable {
        let symbol: String
        let title: LocalizedStringResource
        let text: LocalizedStringResource

        var id: String { symbol }
    }

    private let title: LocalizedStringResource
    private let facts: [Fact]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric private var iconWidth = 28

    var body: some View {
        List(facts) { fact in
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
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        }
        .navigationTitle(Text(title))
        .navigationBarTitleDisplayMode(.inline)
    }

    static var howItWorks: InfoPage {
        InfoPage(title: .howTitle, facts: [
            Fact(symbol: "lock", title: .howClosedTitle, text: .howClosedText),
            Fact(symbol: "timer", title: .howSessionTitle, text: .howSessionText),
            Fact(symbol: "moon", title: .howBreakTitle, text: .howBreakText),
            Fact(symbol: "hourglass", title: .howBudgetTitle, text: .howBudgetText),
            Fact(
                symbol: "lifepreserver", title: .howPassTitle,
                text: .howPassText(minutes: minutesText(SessionRules.emergencyPassMinutes))),
        ])
    }

    /// Only claims what the code does. Whoever adds data, a library or a network call has to change this page too.
    static var privacy: InfoPage {
        InfoPage(title: .privacyTitle, facts: [
            Fact(symbol: "iphone", title: .privacyDeviceTitle, text: .privacyDeviceText),
            Fact(symbol: "eye.slash", title: .privacyAppsTitle, text: .privacyAppsText),
            Fact(symbol: "hand.raised", title: .privacyNothingTitle, text: .privacyNothingText),
        ])
    }
}

#Preview("How It Works") { NavigationStack { InfoPage.howItWorks } }
#Preview("Privacy") { NavigationStack { InfoPage.privacy } }
