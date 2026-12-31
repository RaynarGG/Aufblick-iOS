import AufblickCore
import SwiftUI

/// A few facts to look up.
struct InfoPage: View {
    private let title: LocalizedStringResource
    private let facts: [Fact]
    private var policy: WebPage?

    var body: some View {
        List {
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "rows") { MeasuredRows() }
            #endif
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

#if DEBUG
/// Only for one build.
private struct MeasuredRows: View {
    @Environment(\.openURL) private var openURL
    private let url = URL(string: "https://example.com")!

    private func content(_ title: String) -> some View {
        HStack {
            Text(verbatim: title).frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "arrow.up.right").accessibilityHidden(true)
        }
    }

    var body: some View {
        Section { ForEach(0..<4) { Text(verbatim: "Filler \($0)") } }
        Section {
            Link(destination: url) { Text(verbatim: "RowA link text") }
            Link(destination: url) { content("RowB link stack") }
            Link(destination: url) { content("RowC link ignore").accessibilityElement(children: .ignore).accessibilityLabel(Text(verbatim: "RowC link ignore")) }
            Button { openURL(url) } label: { Text(verbatim: "RowD button text") }
            Button { openURL(url) } label: { content("RowE button stack") }
            Button { openURL(url) } label: { content("RowF button trait") }.accessibilityAddTraits(.isLink)
            Button { openURL(url) } label: { content("RowG button only trait") }
                .accessibilityRemoveTraits(.isButton).accessibilityAddTraits(.isLink)
            NavigationLink(value: SettingsPage.privacy) { Text(verbatim: "RowH navigation") }
            Text(verbatim: "RowI text")
            content("RowJ combined").accessibilityElement(children: .combine)
            Link(destination: url) { content("RowK link represented") }
                .accessibilityRepresentation { Link(destination: url) { Text(verbatim: "RowK link represented") } }
        }
    }
}
#endif

#Preview("How It Works") { NavigationStack { InfoPage.howItWorks } }
#Preview("Privacy") { NavigationStack { InfoPage.privacy } }
