import Foundation

/// What time alone changes on an open screen. While it stays the same, nothing has to be drawn again.
public struct Moment: Equatable, Sendable {
    public let status: BlockingStatus
    /// Minutes, energy and what's done start again every day.
    public let day: DayKey
    /// What someone reached for, while it still counts.
    public let reach: Reach?
    /// Always later than `now`. Another end is another moment, because the screen names the time.
    public let changesAt: Date

    public init(of state: BlockingState, reach: Reach?, at now: Date, calendar: Calendar) {
        status = BlockingPolicy.status(of: state, at: now, calendar: calendar)
        day = DayKey(now, calendar: calendar)
        self.reach = reach.flatMap { $0.counts(at: now) ? $0 : nil }
        let midnight = BlockingPolicy.nextMidnight(after: now, calendar: calendar)
        changesAt = [status.changesAt, self.reach?.endsAt].compactMap(\.self).reduce(midnight, min)
    }
}
