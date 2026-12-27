import Foundation

/// The time that is left, in the whole seconds that a screen shows.
///
/// Counted back from the end, so the time, the ring around sun and moon and the change of the status always agree.
public struct Countdown: Equatable, Sendable {
    public let start: Date
    public let end: Date

    /// Timers fire a moment too early or too late. This early, the next second counts already.
    private static let tolerance: TimeInterval = 0.05

    public init(from start: Date, to end: Date) {
        self.start = start
        self.end = end
    }

    /// The last second is 1, because 0 says that it's over. When the clock is set back, it never shows more than the
    /// whole time.
    public func seconds(at now: Date) -> Int {
        min(total, max(0, Int((end.timeIntervalSince(now) - Self.tolerance).rounded(.up))))
    }

    /// The share that is left, from 1 to 0.
    public func share(at now: Date) -> Double {
        total == 0 ? 0 : Double(seconds(at: now)) / Double(total)
    }

    /// When `seconds` changes next, or `nil` if it's over.
    public func nextChange(after now: Date) -> Date? {
        let seconds = seconds(at: now)
        return seconds == 0 ? nil : end.addingTimeInterval(-Double(seconds - 1))
    }

    private var total: Int {
        max(0, Int((end.timeIntervalSince(start) - Self.tolerance).rounded(.up)))
    }
}
