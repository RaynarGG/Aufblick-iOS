import Foundation

/// The pages about Aufblick on the web. This is the only place that knows their addresses.
///
/// Aufblick never loads them itself: it only hands the address to the system, which opens the browser.
public enum WebPage: CaseIterable, Sendable {
    /// The full privacy policy.
    case privacyPolicy
    /// Answers to common questions, and how to reach us.
    case support

    /// The languages that Aufblick speaks. A new one needs its own pages.
    public enum Language: String, CaseIterable, Sendable {
        case german = "de"
        case english = "en"

        /// - Parameter code: The language the app runs in, such as "de" or "en-GB".
        public init(code: String) {
            self = Locale(identifier: code).language.languageCode.flatMap { Self(rawValue: $0.identifier) } ?? .english
        }
    }

    private static let folder = "https://raynargg.github.io/wsd-privacy/aufblick/"

    func address(in language: Language) -> String {
        let file = switch (self, language) {
        case (.privacyPolicy, .german): "" // The folder's index.html.
        case (.privacyPolicy, .english): "en.html"
        case (.support, .german): "support.html"
        case (.support, .english): "support-en.html"
        }
        return Self.folder + file
    }

    /// `nil` only if an address is broken, which the tests rule out.
    public func url(in language: Language) -> URL? { URL(string: address(in: language)) }
}
