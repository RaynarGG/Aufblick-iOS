import Foundation

/// The introduction on the first start. Every page can be skipped, and once it's over, it never comes back.
public struct Onboarding: Codable, Equatable, Sendable {
    public enum Page: String, Codable, CaseIterable, Sendable {
        /// What Aufblick does, and what follows a session.
        case rule
        case interests
        /// Which apps to protect. Only here it matters whether iOS gives the permission.
        case apps
    }

    public private(set) var page = Page.rule
    public private(set) var isDone = false

    public init() {}

    /// A page from another version only leads back to the start, and never brings back what is over.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        isDone = try container.decode(Bool.self, forKey: .isDone)
        page = (try? container.decode(Page.self, forKey: .page)) ?? .rule
    }

    /// The pages on top of the first one, for the system's navigation.
    public var path: [Page] {
        get { Array(Page.allCases.prefix { $0 != page } + [page]).filter { $0 != .rule } }
        set { if !isDone { page = newValue.last ?? .rule } }
    }

    public mutating func goOn() {
        guard !isDone else { return }
        if let next = Page.allCases.drop(while: { $0 != page }).dropFirst().first { page = next } else { finish() }
    }

    public mutating func finish() { isDone = true }

    /// Whoever has chosen apps has done what all of this is for.
    public mutating func protectedAppsChanged(count: Int) {
        if count > 0 { finish() }
    }
}

/// Remembers how far the introduction got, and tells a new user from one who had Aufblick before there was one.
public struct OnboardingStore {
    private let store: SharedStore<Onboarding?>
    private let defaults: UserDefaults

    /// Where the app and its extensions keep the protected apps.
    public static let protectedAppsKey = "protectedApps.v1"

    public init(defaults: UserDefaults) {
        self.defaults = defaults
        store = SharedStore(key: "onboarding.v1", empty: nil, defaults: defaults)
    }

    /// Has to come before anything else reads or saves on the first start, or its traces look like those of earlier use.
    /// The start itself is saved for the same reason: whoever closes the app in the middle goes on there.
    public func begin(toDoFile: URL?) -> Onboarding {
        if let begun = store.load() { return begun }
        var onboarding = Onboarding()
        if hasBeenUsed(toDoFile: toDoFile) { onboarding.finish() }
        save(onboarding)
        return onboarding
    }

    public func save(_ onboarding: Onboarding) { store.save(onboarding) }

    /// Only asks whether something is there, not whether it can be read: damaged data comes from earlier use as well.
    private func hasBeenUsed(toDoFile: URL?) -> Bool {
        let keys = [
            Self.protectedAppsKey, SharedStore<BlockingState>.key, SharedStore<TodayState>.key, SharedStore<Reach?>.key,
        ]
        return keys.contains { defaults.object(forKey: $0) != nil }
            || toDoFile.map { FileManager.default.fileExists(atPath: $0.path) } == true
    }
}
