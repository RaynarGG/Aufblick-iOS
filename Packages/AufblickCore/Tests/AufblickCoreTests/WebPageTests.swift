import Foundation
import Testing
@testable import AufblickCore

/// The addresses that Aufblick hands to the browser. A typing error here would only show once someone needs help.
@Suite struct WebPageTests {
    @Test(arguments: WebPage.allCases, WebPage.Language.allCases)
    func everyAddressIsWellFormed(page: WebPage, language: WebPage.Language) throws {
        let address = page.address(in: language)
        // Strict, because `URL(string:)` on its own quietly repairs characters that don't belong there.
        let url = try #require(URL(string: address, encodingInvalidCharacters: false))
        #expect(url.scheme == "https")
        #expect(url.host() == "raynargg.github.io")
        #expect(url.path().hasPrefix("/wsd-privacy/aufblick/"))
        #expect(url.query() == nil && url.fragment() == nil)
        #expect(page.url(in: language) == url)
    }

    @Test func everyLanguageHasItsOwnPages() {
        let addresses = WebPage.allCases.flatMap { page in WebPage.Language.allCases.map { page.address(in: $0) } }
        #expect(Set(addresses).count == WebPage.allCases.count * WebPage.Language.allCases.count)
    }

    @Test(arguments: [("de", WebPage.Language.german), ("de-AT", .german), ("en", .english), ("en-GB", .english)])
    func followsTheLanguageOfTheApp(code: String, language: WebPage.Language) {
        #expect(WebPage.Language(code: code) == language)
    }

    /// The app has no other texts then either.
    @Test(arguments: ["fr", "Base", ""]) func anyOtherLanguageLeadsToTheEnglishPages(code: String) {
        #expect(WebPage.Language(code: code) == .english)
    }
}
