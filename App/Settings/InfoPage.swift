import AufblickCore
import SwiftUI

/// A few facts to look up.
struct InfoPage: View {
    private let title: LocalizedStringResource
    private let facts: [Fact]
    private var showsWebPages = false

    var body: some View {
        List {
            if showsWebPages {
                // Above the facts, because with large text nobody would find it below them.
                Section {
                    // With the version, because that's what we ask for when someone writes to us.
                    WebLink(
                        title: .supportTitle, page: .support,
                        detail: .settingsVersion(version: Bundle.main.versionAndBuild))
                    WebLink(title: .privacyPolicy, page: .privacyPolicy)
                }
            }
            Section {
                ForEach(facts) { FactRow(fact: $0).padding(.vertical, 4) }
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

    /// Where to get help, the full policy, and what matters most about privacy. Only claims what the code does. Whoever adds
    /// data, a library or a network call has to change this page too.
    static var helpAndPrivacy: InfoPage {
        InfoPage(title: .helpAndPrivacyTitle, facts: [
            Fact(symbol: "iphone", title: .privacyDeviceTitle, text: .privacyDeviceText),
            Fact(symbol: "eye.slash", title: .privacyAppsTitle, text: .privacyAppsText),
            Fact(symbol: "hand.raised", title: .privacyNothingTitle, text: .privacyNothingText),
        ], showsWebPages: true)
    }
}

#Preview("How It Works") { NavigationStack { InfoPage.howItWorks } }
#Preview("Help & Privacy") { NavigationStack { InfoPage.helpAndPrivacy } }
