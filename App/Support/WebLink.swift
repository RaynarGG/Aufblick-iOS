import AufblickCore
import SwiftUI

/// A row that opens a page in the browser. The app itself loads nothing, that's up to the system.
struct WebLink: View {
    let title: LocalizedStringResource
    let page: WebPage
    var detail: LocalizedStringResource?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if let url = page.url(in: .ofTheApp) {
            Link(destination: url) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                        if let detail {
                            Text(detail).font(.footnote).foregroundStyle(Theme.secondaryText)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // At the largest sizes the text needs the room, and VoiceOver hears it from the hint.
                    if !dynamicTypeSize.isAccessibilitySize {
                        Image(systemName: "arrow.up.right")
                            .foregroundStyle(Theme.secondaryText)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(.rect)
            }
            // One element, not a link with texts inside. The Dynamic Type audit also reports such a text once it leaves the
            // screen at a larger size.
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text(.webOpensInBrowser))
            // Lets the UI tests see where it leads.
            .accessibilityIdentifier(url.absoluteString)
        }
    }
}

extension WebPage.Language {
    /// The language of the texts on screen, which can differ from the one of the iPhone.
    static var ofTheApp: Self { Self(code: Bundle.main.preferredLocalizations.first ?? "") }
}

extension Bundle {
    /// "0.8.0 (57)", as TestFlight shows it too. Helps to understand a report.
    var versionAndBuild: String {
        let version = object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let build = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return "\(version) (\(build))"
    }
}

#Preview {
    Form { WebLink(title: .supportTitle, page: .support) }
}
