import AufblickCore
import SwiftUI

/// A few facts to look up.
struct InfoPage: View {
    private let title: LocalizedStringResource
    private let facts: [Fact]
    private var policy: WebPage?

    var body: some View {
        List {
            Section {
                ForEach(facts) { FactRow(fact: $0).padding(.vertical, 4) }
            }
            if let policy {
                Section { WebLink(title: .privacyPolicy, page: policy) }
            }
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
        ], policy: .privacyPolicy)
    }
}

#Preview("How It Works") { NavigationStack { InfoPage.howItWorks } }
#Preview("Privacy") { NavigationStack { InfoPage.privacy } }
