import Foundation

/// A moment to think on the way into the apps. Only that way takes longer: whoever turns back never waits.
///
/// Someone who sets out again starts with a new one, so closing and opening the question is no shortcut. It runs on a
/// clock that nobody can set, because setting the iPhone's own clock forward would be one.
public struct Wait: Identifiable, Equatable, Sendable {
    /// What it leads to.
    public enum Way: Sendable {
        case session, reminder, emergencyPass

        /// The pass takes longer, because it's a way around what someone agreed to before.
        var length: Duration {
            switch self {
            case .session, .reminder: .seconds(5)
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

    /// When the button works.
    public var end: Instant { start + length }

    /// How many of `count` rows can be seen by now. They appear one after the other from top to bottom, the last one before the
    /// button is ready, so there's time to read each of them.
    public func rowsShown(at now: Instant, of count: Int) -> Int {
        isOver(at: now) ? count : (0..<count).filter { appearance(of: $0, among: count) <= now }.count
    }

    /// When the next one appears, or `nil` if all are there.
    public func nextRow(after now: Instant, of count: Int) -> Instant? {
        isOver(at: now) ? nil : (0..<count).map { appearance(of: $0, among: count) }.first { $0 > now }
    }

    private func appearance(of row: Int, among count: Int) -> Instant { start + length * (row + 1) / (count + 1) }
}
