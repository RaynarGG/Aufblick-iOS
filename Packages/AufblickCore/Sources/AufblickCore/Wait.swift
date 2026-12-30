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

    /// How long an idea stands in the button. A line of up to 30 characters takes about two seconds to read, and there should
    /// be a moment left to picture it. One idea per second would only be something else that flickers.
    private static let ideaTime = Duration.milliseconds(2_500)

    /// Whose turn it is among `count` ideas, or `nil` if there are none or the wait is over. Nobody has a second turn, so
    /// few ideas stay longer.
    public func turn(at now: Instant, of count: Int) -> Int? {
        isOver(at: now) || count < 1 ? nil : turns(of: count).filter { $0 <= now }.count
    }

    /// When each idea makes room for the next one.
    private func turns(of count: Int) -> [Instant] {
        let shown = min(count, max(1, Int(length / Self.ideaTime)))
        return (1..<max(1, shown)).map { start + length * $0 / shown }
    }

    /// The whole seconds that are left. 0 means that it's over.
    func seconds(at now: Instant) -> Int { max(0, Self.wholeSeconds(from: now, to: end)) }

    /// How many seconds it starts with.
    private var total: Int { Self.wholeSeconds(from: start, to: end) }

    /// The share that has passed, from 0 to 1, in steps of a second. The button rests in between.
    public func share(at now: Instant) -> Double {
        total == 0 ? 1 : Double(total - seconds(at: now)) / Double(total)
    }

    /// When `share` or the turn among so many ideas changes next, or `nil` if it's over.
    public func nextChange(after now: Instant, ideas count: Int) -> Instant? {
        let seconds = seconds(at: now)
        guard seconds > 0 else { return nil }
        let nextSecond = end - .seconds(seconds - 1)
        return turns(of: count).first { $0 > now }.map { min($0, nextSecond) } ?? nextSecond
    }

    private var end: Instant { start + length }

    private static func wholeSeconds(from now: Instant, to end: Instant) -> Int {
        Int((now.duration(to: end) / .seconds(1)).rounded(.up))
    }
}
