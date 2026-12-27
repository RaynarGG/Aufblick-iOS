import Foundation

/// A moment to think on the way into the apps. Only that way takes longer: whoever turns back never waits.
///
/// Someone who sets out again starts with a new one, so closing and opening the question is no shortcut. It runs on a
/// clock that nobody can set, because setting the iPhone's own clock forward would be one.
public struct Wait: Identifiable, Equatable, Sendable {
    /// What it leads to.
    public enum Way: Sendable {
        case session, emergencyPass

        /// The pass takes longer, because it's a way around what someone agreed to before.
        var length: Duration {
            switch self {
            case .session: .seconds(5)
            case .emergencyPass: .seconds(15)
            }
        }
    }

    public typealias Instant = ContinuousClock.Instant

    public let way: Way
    private let start: Instant
    private let length: Duration

    public var id: Instant { start }

    /// Only previews and UI tests choose another `length`.
    public init(for way: Way, length: Duration? = nil, from start: Instant = .now) {
        self.way = way
        self.start = start
        self.length = length ?? way.length
    }

    public func isOver(at now: Instant) -> Bool { now >= end }

    /// The whole seconds that are left. 0 means that it's over.
    public func seconds(at now: Instant) -> Int { max(0, Self.wholeSeconds(from: now, to: end)) }

    /// How many seconds it starts with.
    public var total: Int { Self.wholeSeconds(from: start, to: end) }

    /// The share that has passed, from 0 to 1, in the same steps as `seconds`.
    public func share(at now: Instant) -> Double {
        total == 0 ? 1 : Double(total - seconds(at: now)) / Double(total)
    }

    /// When `seconds` changes next, or `nil` if it's over.
    public func nextChange(after now: Instant) -> Instant? {
        let seconds = seconds(at: now)
        return seconds == 0 ? nil : end - .seconds(seconds - 1)
    }

    private var end: Instant { start + length }

    private static func wholeSeconds(from now: Instant, to end: Instant) -> Int {
        Int((now.duration(to: end) / .seconds(1)).rounded(.up))
    }
}
