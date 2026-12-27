import AufblickCore
import Foundation
import ManagedSettings

/// Apple's token for what someone reached for. The core only keeps it as data that it can't read.
nonisolated enum ReachedItem {
    case app(ApplicationToken)
    case website(WebDomainToken)
    case category(ActivityCategoryToken)

    /// `nil` if the token can't be read back.
    init?(_ reach: Reach) {
        let item: Self? = switch reach.kind {
        case .app: Self.token(of: reach).map(Self.app)
        case .website: Self.token(of: reach).map(Self.website)
        case .category: Self.token(of: reach).map(Self.category)
        }
        guard let item else { return nil }
        self = item
    }

    /// `nil` if the token can't be turned into data.
    func reach(at now: Date) -> Reach? {
        switch self {
        case .app(let token): Self.reach(.app, token, at: now)
        case .website(let token): Self.reach(.website, token, at: now)
        case .category(let token): Self.reach(.category, token, at: now)
        }
    }

    private static func token<Item>(of reach: Reach) -> Token<Item>? {
        try? JSONDecoder().decode(Token<Item>.self, from: reach.token)
    }

    private static func reach<Item>(_ kind: Reach.Kind, _ token: Token<Item>, at now: Date) -> Reach? {
        (try? JSONEncoder().encode(token)).map { Reach(kind: kind, token: $0, at: now) }
    }
}
