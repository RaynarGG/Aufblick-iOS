import Foundation

/// Remembers whether the permission for Screen Time was gone since the apps were chosen. According to Apple, the choice is void
/// then, and nothing tells whether that's true. So Aufblick asks for the apps once more.
public struct PermissionDoubts: Codable, Equatable, Sendable {
    public enum Permission: Sendable {
        case given
        /// iOS doesn't have it, but doesn't say either that someone took it back. Developers report this for a permission that
        /// was withdrawn, once the app starts again. Right after the start it may also just not be known yet.
        case missing
        /// iOS says so outright.
        case withdrawn
    }

    /// Until someone has looked at the choice.
    public private(set) var shouldChooseAgain = false
    private var isMissing = false
    /// Whether someone was away from Aufblick since the permission went missing. Only then they can have given it back in the
    /// iOS Settings. Not stored: whenever the app starts, they were.
    private var wasAway = true

    private enum CodingKeys: CodingKey { case shouldChooseAgain, isMissing }

    public init() {}

    /// Adds what is stored, in case it couldn't be read when the app started. Otherwise the next change would write over it.
    public mutating func include(_ stored: PermissionDoubts) {
        shouldChooseAgain = shouldChooseAgain || stored.shouldChooseAgain
        isMissing = isMissing || stored.isMissing
    }

    public mutating func read(_ permission: Permission, hasApps: Bool) {
        switch permission {
        case .given:
            // If it's back without anyone leaving, iOS was only late to say so.
            if isMissing, wasAway { shouldChooseAgain = true }
            isMissing = false
        case .missing where hasApps:
            if !isMissing { wasAway = false }
            isMissing = true
        case .withdrawn where hasApps:
            shouldChooseAgain = true
        case .missing, .withdrawn:
            break
        }
    }

    /// Aufblick goes to the background.
    public mutating func leave() { wasAway = true }

    /// Someone gave it back when Aufblick asked for it.
    public mutating func permissionIsBack(hasApps: Bool) {
        if hasApps { shouldChooseAgain = true }
        isMissing = false
    }

    /// Someone has seen in Apple's picker which apps are chosen, whether they changed anything or not.
    public mutating func choiceIsChecked() {
        shouldChooseAgain = false
        isMissing = false
    }
}
