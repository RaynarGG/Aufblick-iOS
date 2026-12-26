import Foundation

/// Everything the app and its Screen Time extensions need to agree on. Shared through the app group.
///
/// The state is purely time-based: nothing has to "fire" for a break to end. `BlockingPolicy` reads
/// this value together with the current time and derives the status.
public struct BlockingState: Codable, Equatable, Sendable {
    /// Minutes of session time the user allows per day, across all protected apps.
    public var dailyBudgetMinutes: Int
    public var sessionStart: Date?
    public var sessionEnd: Date?
    /// End of the break that follows a session. The break is exactly as long as the session.
    public var pauseEnd: Date?
    public var emergencyEnd: Date?
    public var emergencyPassDay: DayKey?
    public var budgetDay: DayKey?
    public var budgetUsedMinutes: Int
    /// Preselected in the picker and offered on the shield.
    public var lastChosenMinutes: Int

    public init(
        dailyBudgetMinutes: Int = 45,
        sessionStart: Date? = nil,
        sessionEnd: Date? = nil,
        pauseEnd: Date? = nil,
        emergencyEnd: Date? = nil,
        emergencyPassDay: DayKey? = nil,
        budgetDay: DayKey? = nil,
        budgetUsedMinutes: Int = 0,
        lastChosenMinutes: Int = 5
    ) {
        self.dailyBudgetMinutes = dailyBudgetMinutes
        self.sessionStart = sessionStart
        self.sessionEnd = sessionEnd
        self.pauseEnd = pauseEnd
        self.emergencyEnd = emergencyEnd
        self.emergencyPassDay = emergencyPassDay
        self.budgetDay = budgetDay
        self.budgetUsedMinutes = budgetUsedMinutes
        self.lastChosenMinutes = lastChosenMinutes
    }

    /// Session minutes already spent on the day that contains `now`.
    public func usedMinutes(at now: Date, calendar: Calendar) -> Int {
        budgetDay == DayKey(now, calendar: calendar) ? budgetUsedMinutes : 0
    }

    public func remainingMinutes(at now: Date, calendar: Calendar) -> Int {
        max(0, dailyBudgetMinutes - usedMinutes(at: now, calendar: calendar))
    }
}
