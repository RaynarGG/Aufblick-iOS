import Foundation

/// What someone reached for when the shield sent them to Aufblick.
///
/// Aufblick never learns which app it was. Apple's token stays as opaque here as it arrives, and only iOS can
/// turn it into an icon and a name.
public struct Reach: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case app, website, category }

    /// Enough to look at the ideas first. Later, the moment has passed.
    private static let lifetime: TimeInterval = 5 * 60

    public let kind: Kind
    public let token: Data
    public let at: Date

    public init(kind: Kind, token: Data, at: Date) {
        self.kind = kind
        self.token = token
        self.at = at
    }

    public var endsAt: Date { at.addingTimeInterval(Self.lifetime) }

    public func counts(at now: Date) -> Bool {
        now < endsAt && now >= at.addingTimeInterval(-BlockingPolicy.clockTolerance)
    }
}
