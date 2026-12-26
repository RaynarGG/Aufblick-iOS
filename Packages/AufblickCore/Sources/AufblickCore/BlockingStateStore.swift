import Foundation

/// Loads and saves the shared state. The app and its extensions pass the same app-group defaults.
public struct BlockingStateStore {
    static let key = "blockingState.v1"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// Unreadable data counts as a fresh start, because a shield that crashes protects nobody.
    public func load() -> BlockingState {
        guard let data = defaults.data(forKey: Self.key),
              let state = try? JSONDecoder().decode(BlockingState.self, from: data)
        else { return BlockingState() }
        return state
    }

    public func save(_ state: BlockingState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
