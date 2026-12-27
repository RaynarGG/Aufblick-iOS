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
    /// Clocks get corrected by a few seconds all the time. More than this means the clock was set back.
    static let clockTolerance: TimeInterval = 60

    public static func status(of state: BlockingState, at now: Date, calendar: Calendar) -> BlockingStatus {
        let passLength = TimeInterval(SessionRules.emergencyPassMinutes * 60)
        if let end = state.emergencyEnd, isRunning(from: end.addingTimeInterval(-passLength), until: end, at: now) {
            return .emergency(until: end)
        }
        // The last session of the day may run on although it used up the budget.
        if let end = state.sessionEnd, isRunning(from: state.sessionStart, until: end, at: now) {
            return .session(until: end)
        }

        let remaining = state.remainingMinutes(at: now, calendar: calendar)
        if remaining == 0 { return .limitReached(resetsAt: budgetReset(of: state, after: now, calendar: calendar)) }
        if let end = state.pauseEnd, isRunning(from: state.sessionStart, until: end, at: now) {
            return .pause(until: end)
        }
        return .ready(remainingMinutes: remaining)
    }

    /// Every moment after `now` at which the status changes by itself, or at least the minutes used today.
    public static func statusChanges(of state: BlockingState, after now: Date, calendar: Calendar) -> [Date] {
        var changes: Set = [nextMidnight(after: now, calendar: calendar)]
        // Session, break and midnight can follow each other without the user doing anything.
        var moment = now
        for _ in 0..<5 {
            guard let next = status(of: state, at: moment, calendar: calendar).changesAt else { break }
            changes.insert(next)
            moment = next
        }
        return changes.sorted()
    }

    /// Checking the start as well keeps apps from staying open for a day when the clock is set back.
    private static func isRunning(from start: Date?, until end: Date, at now: Date) -> Bool {
        guard let start, now < end else { return false }
        return now >= start.addingTimeInterval(-clockTolerance)
    }

    /// The budget can belong to tomorrow already, after a flight west or a change of the clock.
    private static func budgetReset(of state: BlockingState, after now: Date, calendar: Calendar) -> Date {
        let midnight = nextMidnight(after: now, calendar: calendar)
        guard state.budgetDay == DayKey(midnight, calendar: calendar) else { return midnight }
        return nextMidnight(after: midnight, calendar: calendar)
    }

    static func nextMidnight(after now: Date, calendar: Calendar) -> Date {
        let today = calendar.startOfDay(for: now)
        // startOfDay again: some time zones skip midnight on the day the clocks change.
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? now.addingTimeInterval(86_400)
        return calendar.startOfDay(for: tomorrow)
    }
}
