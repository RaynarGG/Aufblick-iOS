import Foundation

/// How to make Screen Time call back when a session ends.
///
/// `DeviceActivitySchedule` rejects intervals under 15 minutes (`intervalTooShort`). For a shorter
/// session the interval is stretched, and the *warning* before its end lands on the real end instead.
public struct MonitorPlan: Equatable, Sendable {
    /// One minute above Apple's limit, so rounding to whole seconds can never fall below it.
    static let shortestInterval: TimeInterval = 16 * 60

    public let intervalStart: Date
    public let intervalEnd: Date
    /// Seconds before `intervalEnd` at which the extension must close the apps, or `nil` if the
    /// interval ends together with the session.
    public let warning: TimeInterval?

    public init(from start: Date, until end: Date) {
        intervalStart = start
        let length = end.timeIntervalSince(start)
        if length >= Self.shortestInterval {
            intervalEnd = end
            warning = nil
        } else {
            intervalEnd = start.addingTimeInterval(Self.shortestInterval)
            warning = Self.shortestInterval - length
        }
    }
}
