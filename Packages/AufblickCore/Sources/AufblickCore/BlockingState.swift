import Foundation

/// Everything the app and its Screen Time extensions need to agree on. Shared through the app group.
///
/// The state is purely time-based: nothing has to "fire" for a break to end. `BlockingPolicy` reads
/// this value together with the current time and derives the status.
public struct BlockingState: Codable, Equatable, Sendable {
    public var method: BlockingMethod
    /// How long the apps stay open until the next reminder.
    public var reminderMinutes: Int
    /// Minutes of session time the user allows per day, across all protected apps.
    public var dailyBudgetMinutes: Int
    /// Since when and until when the apps are open. With Reminders, that's the time until the next one.
    public var sessionStart: Date?
    public var sessionEnd: Date?
    /// End of the break that follows a session. The break is exactly as long as the session. None follows with Reminders.
    public var pauseEnd: Date?
    public var emergencyEnd: Date?
    public var emergencyPassDay: DayKey?
    public var budgetDay: DayKey?
    public var budgetUsedMinutes: Int
    /// Preselected in the picker and offered on the shield.
    public var lastChosenMinutes: Int

    public init(
        method: BlockingMethod = .chooseTime,
        reminderMinutes: Int = 10,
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
        self.method = method
        self.reminderMinutes = reminderMinutes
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

    public var settings: BlockingSettings {
        get {
            BlockingSettings(method: method, reminderMinutes: reminderMinutes, dailyBudgetMinutes: dailyBudgetMinutes)
        }
        set {
            (method, reminderMinutes, dailyBudgetMinutes) =
                (newValue.method, newValue.reminderMinutes, newValue.dailyBudgetMinutes)
        }
    }

    /// Session minutes already spent on the day that contains `now`.
    public func usedMinutes(at now: Date, calendar: Calendar) -> Int {
        budgetDay?.counts(at: now, calendar: calendar) == true ? budgetUsedMinutes : 0
    }

    public func remainingMinutes(at now: Date, calendar: Calendar) -> Int {
        max(0, dailyBudgetMinutes - usedMinutes(at: now, calendar: calendar))
    }

    /// Whether these settings would close the apps for the rest of the day, because the minutes of the budget are used already.
    public func wouldBeSpent(with settings: BlockingSettings, at now: Date, calendar: Calendar) -> Bool {
        settings.method == .chooseTime && settings.dailyBudgetMinutes <= usedMinutes(at: now, calendar: calendar)
    }
}

extension BlockingState {
    /// Fields that an older version didn't store yet get their default, and the rest is kept.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let fresh = BlockingState()
        // Before there were two, everybody chose a time. One that only a later version knows counts as that as well, because
        // it's the stricter one.
        let method = try? values.decodeIfPresent(String.self, forKey: .method)
        let reminder = try? values.decodeIfPresent(Int.self, forKey: .reminderMinutes)
        self.init(
            method: method.flatMap(BlockingMethod.init) ?? fresh.method,
            reminderMinutes: reminder.flatMap { SessionRules.reminderChoices.contains($0) ? $0 : nil } ?? fresh.reminderMinutes,
            dailyBudgetMinutes: try values.decodeIfPresent(Int.self, forKey: .dailyBudgetMinutes) ?? fresh.dailyBudgetMinutes,
            sessionStart: try values.decodeIfPresent(Date.self, forKey: .sessionStart),
            sessionEnd: try values.decodeIfPresent(Date.self, forKey: .sessionEnd),
            pauseEnd: try values.decodeIfPresent(Date.self, forKey: .pauseEnd),
            emergencyEnd: try values.decodeIfPresent(Date.self, forKey: .emergencyEnd),
            emergencyPassDay: try values.decodeIfPresent(DayKey.self, forKey: .emergencyPassDay),
            budgetDay: try values.decodeIfPresent(DayKey.self, forKey: .budgetDay),
            budgetUsedMinutes: try values.decodeIfPresent(Int.self, forKey: .budgetUsedMinutes) ?? fresh.budgetUsedMinutes,
            lastChosenMinutes: try values.decodeIfPresent(Int.self, forKey: .lastChosenMinutes) ?? fresh.lastChosenMinutes)
    }
}
