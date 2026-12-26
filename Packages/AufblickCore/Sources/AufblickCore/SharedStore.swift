import Foundation

/// Loads and saves one value. The app and its extensions pass the same app-group defaults.
public struct SharedStore<Value: Codable> {
    private let key: String
    private let empty: Value
    private let defaults: UserDefaults

    init(key: String, empty: Value, defaults: UserDefaults) {
        self.key = key
        self.empty = empty
        self.defaults = defaults
    }

    /// Unreadable data counts as a fresh start, because a shield that crashes protects nobody.
    public func load() -> Value {
        guard let data = defaults.data(forKey: key), let value = try? JSONDecoder().decode(Value.self, from: data)
        else { return empty }
        return value
    }

    public func save(_ value: Value) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }
}

public typealias BlockingStateStore = SharedStore<BlockingState>
public typealias TodayStore = SharedStore<TodayState>

extension SharedStore<BlockingState> {
    static var key: String { "blockingState.v1" }

    public init(defaults: UserDefaults) {
        self.init(key: Self.key, empty: BlockingState(), defaults: defaults)
    }
}

extension SharedStore<TodayState> {
    public init(defaults: UserDefaults) {
        self.init(key: "todayState.v1", empty: TodayState(), defaults: defaults)
    }
}
