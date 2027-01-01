/// What opening a protected app leads to.
public enum BlockingMethod: String, Codable, CaseIterable, Sendable {
    /// Someone chooses how long. Then comes a break of the same length, and a budget limits the day.
    case chooseTime
    /// After a moment to think, the apps open until the next reminder. Nothing is ever closed for good.
    case reminders
}

/// What someone can change about the deal, and always at once: the budget only means something for one of the methods.
public struct BlockingSettings: Equatable, Sendable {
    public var method: BlockingMethod
    /// How long the apps stay open until the next reminder.
    public var reminderMinutes: Int
    public var dailyBudgetMinutes: Int

    public init(method: BlockingMethod = .chooseTime, reminderMinutes: Int = 10, dailyBudgetMinutes: Int = 45) {
        self.method = method
        self.reminderMinutes = reminderMinutes
        self.dailyBudgetMinutes = dailyBudgetMinutes
    }

    /// The next shorter or longer time until a reminder, or `nil` if there's none.
    public func reminder(longer: Bool) -> Int? {
        longer
            ? SessionRules.reminderChoices.first { $0 > reminderMinutes }
            : SessionRules.reminderChoices.last { $0 < reminderMinutes }
    }
}
