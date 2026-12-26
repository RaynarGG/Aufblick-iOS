import Foundation

/// How to make Screen Time call back when a session ends.
///
/// The *warning* before the end of the interval lands on the real end of the session, for two reasons:
/// `DeviceActivitySchedule` rejects intervals under 15 minutes (`intervalTooShort`), and the end of the
/// interval then is a second callback in case the first one is lost or comes too early.
public struct MonitorPlan: Equatable, Sendable {
    /// One minute above Apple's limit, so rounding to whole seconds can never fall below it.
    static let shortestInterval: TimeInterval = 16 * 60
    static let shortestWarning: TimeInterval = 60

    public let intervalStart: Date
    public let intervalEnd: Date
    /// Seconds before `intervalEnd` at which the extension must close the apps.
    public let warning: TimeInterval

    public init(from start: Date, until end: Date) {
        intervalStart = start
        intervalEnd = max(start.addingTimeInterval(Self.shortestInterval), end.addingTimeInterval(Self.shortestWarning))
        warning = intervalEnd.timeIntervalSince(end)
    }
}
