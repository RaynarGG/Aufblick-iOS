/// The protected apps, categories and websites. In the app, that's Apple's `FamilyActivitySelection`, whose tokens only exist
/// on an iPhone. This says what the rules need to know about it, so they can be tested without one.
public protocol ProtectedChoice: Equatable {
    associatedtype App: Hashable
    associatedtype Category: Hashable
    associatedtype Website: Hashable

    var applicationTokens: Set<App> { get set }
    var categoryTokens: Set<Category> { get set }
    var webDomainTokens: Set<Website> { get set }
}

/// How many single apps iOS can close at once, and just as many websites. Apple's documentation of `ShieldSettings` says so for
/// both. Developers report that with one more, iOS closes none of them and says nothing.
public let shieldLimit = 50

extension ProtectedChoice {
    public var count: Int { applicationTokens.count + categoryTokens.count + webDomainTokens.count }

    /// Categories don't count: Apple allows 50 of them too, but has far fewer.
    public var fits: Bool { applicationTokens.count <= shieldLimit && webDomainTokens.count <= shieldLimit }

    /// Both together. Only a kind that was too long already gives way to the new one: a version that didn't count may have
    /// stored it, iOS most likely closed none of it, and with it no other choice would ever fit.
    func adding(_ other: Self) -> Self {
        func together<Token>(_ mine: Set<Token>, _ others: Set<Token>) -> Set<Token> {
            mine.count > shieldLimit ? others : mine.union(others)
        }
        var all = self
        all.applicationTokens = together(applicationTokens, other.applicationTokens)
        all.categoryTokens = categoryTokens.union(other.categoryTokens)
        all.webDomainTokens = together(webDomainTokens, other.webDomainTokens)
        return all
    }
}

/// iOS couldn't close that many, so nothing was saved.
public enum TooManyApps: Error {
    /// The choice alone is too long.
    case chosen
    /// It's only too long together with the earlier one, which stays closed until the settings can change again.
    case withEarlierOnes
}
