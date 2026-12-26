import Foundation

/// What the protected apps are doing right now.
public enum BlockingStatus: Equatable, Sendable {
    /// The once-a-day emergency pass is running. Apps are open.
    case emergency(until: Date)
    /// A session the user started is running. Apps are open.
    case session(until: Date)
    /// Today's budget is spent. Apps stay closed until the next local midnight.
    case limitReached(resetsAt: Date)
    /// The break after a session. Apps are closed.
    case pause(until: Date)
    /// Apps are closed, and a session can start.
    case ready(remainingMinutes: Int)

    /// Whether the shield is lifted.
    public var appsAreOpen: Bool {
        switch self {
        case .emergency, .session: true
        case .limitReached, .pause, .ready: false
        }
    }

    /// When the status changes by itself, or `nil` if only the user can change it.
    public var changesAt: Date? {
        switch self {
        case .emergency(let date), .session(let date), .pause(let date): date
        case .limitReached(let date): date
        case .ready: nil
        }
    }
}

/// Derives the current status. The app, the shield and the monitor extension all go through here,
/// so they can never disagree. First match wins.
public enum BlockingPolicy {
    public static func status(of state: BlockingState, at now: Date, calendar: Calendar) -> BlockingStatus {
        if let end = state.emergencyEnd, now < end { return .emergency(until: end) }
        // The last session of the day may run on although it used up the budget.
        if let end = state.sessionEnd, now < end { return .session(until: end) }

        let remaining = state.remainingMinutes(at: now, calendar: calendar)
        if remaining == 0 { return .limitReached(resetsAt: nextMidnight(after: now, calendar: calendar)) }
        if let end = state.pauseEnd, now < end { return .pause(until: end) }
        return .ready(remainingMinutes: remaining)
    }

    static func nextMidnight(after now: Date, calendar: Calendar) -> Date {
        let today = calendar.startOfDay(for: now)
        // startOfDay again: some time zones skip midnight on the day the clocks change.
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? now.addingTimeInterval(86_400)
        return calendar.startOfDay(for: tomorrow)
    }
}
