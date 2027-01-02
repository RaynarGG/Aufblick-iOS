import Foundation

public enum SessionError: Error, Equatable, Sendable {
    /// Apps are already open, on a break, or the budget is spent.
    case notAllowedNow
    case exceedsBudget
    case emergencyPassUsed
    case budgetNotOffered
    case reminderNotOffered
    /// The budget would end the day.
    case needsConfirmation
    /// The moment to think isn't over yet.
    case tooEarly
}

/// The product's core rule: you choose how long, and the break afterwards takes just as long. Whoever prefers Reminders goes on
/// after a moment, as often as they like.
public enum SessionRules {
    public static let choices = [2, 5, 10, 15, 30]
    public static let emergencyPassMinutes = 3
    /// What the daily budget can be, in minutes.
    public static let budgets = 15...180
    public static let budgetStep = 5
    /// How many minutes the apps can stay open until the next reminder.
    public static let reminderChoices = [5, 10, 15, 30]

    /// Session lengths that still fit today's budget. A small rest is offered as one last choice.
    public static func availableChoices(remainingMinutes: Int) -> [Int] {
        guard remainingMinutes > 0 else { return [] }
        let fitting = choices.filter { $0 <= remainingMinutes }
        return fitting.isEmpty ? [remainingMinutes] : fitting
    }

    /// Starts a session. The full length counts toward the budget, and leaving early changes nothing.
    public static func start(
        minutes: Int,
        in state: BlockingState,
        at now: Date,
        calendar: Calendar
    ) throws(SessionError) -> BlockingState {
        guard case .ready(let remaining) = BlockingPolicy.status(of: state, at: now, calendar: calendar) else {
            throw .notAllowedNow
        }
        guard minutes > 0, minutes <= remaining else { throw .exceedsBudget }

        var next = state
        let length = TimeInterval(minutes * 60)
        next.sessionStart = now
        next.sessionEnd = now.addingTimeInterval(length)
        next.pauseEnd = now.addingTimeInterval(2 * length)
        let used = state.usedMinutes(at: now, calendar: calendar)
        next.budgetUsedMinutes = used + minutes
        // A budget that already belongs to tomorrow stays there, or going back and forth would renew it.
        if used == 0 { next.budgetDay = DayKey(now, calendar: calendar) }
        if choices.contains(minutes) { next.lastChosenMinutes = minutes }
        return next
    }

    /// With Reminders: opens the apps until the next one. It costs nothing, and no break follows.
    public static func goOn(
        in state: BlockingState, at now: Date, calendar: Calendar
    ) throws(SessionError) -> BlockingState {
        guard BlockingPolicy.status(of: state, at: now, calendar: calendar) == .reminder else { throw .notAllowedNow }
        var next = state
        next.sessionStart = now
        next.sessionEnd = now.addingTimeInterval(TimeInterval(state.reminderMinutes * 60))
        next.pauseEnd = nil
        return next
    }

    /// What comes after a session that starts now: its break, or the end of the day if it uses up the budget. `nil` if it
    /// can't start.
    public static func statusAfterSession(
        minutes: Int, in state: BlockingState, at now: Date, calendar: Calendar
    ) -> BlockingStatus? {
        guard let next = try? start(minutes: minutes, in: state, at: now, calendar: calendar), let end = next.sessionEnd
        else { return nil }
        return BlockingPolicy.status(of: next, at: end, calendar: calendar)
    }

    /// The only way out of a break or a spent budget: three minutes, once per calendar day.
    public static func useEmergencyPass(
        in state: BlockingState,
        at now: Date,
        calendar: Calendar
    ) throws(SessionError) -> BlockingState {
        switch BlockingPolicy.status(of: state, at: now, calendar: calendar) {
        case .pause, .limitReached: break
        case .emergency, .session, .ready, .reminder, .untilReminder: throw .notAllowedNow
        }
        let today = DayKey(now, calendar: calendar)
        guard state.emergencyPassDay?.counts(at: now, calendar: calendar) != true else { throw .emergencyPassUsed }

        var next = state
        next.emergencyPassDay = today
        next.emergencyEnd = now.addingTimeInterval(TimeInterval(emergencyPassMinutes * 60))
        return next
    }

    public static func canUseEmergencyPass(in state: BlockingState, at now: Date, calendar: Calendar) -> Bool {
        (try? useEmergencyPass(in: state, at: now, calendar: calendar)) != nil
    }

    /// Whether this way into the apps leads somewhere right now.
    public static func isOpen(_ way: Wait.Way, in state: BlockingState, at now: Date, calendar: Calendar) -> Bool {
        switch way {
        case .session:
            if case .ready = BlockingPolicy.status(of: state, at: now, calendar: calendar) { true } else { false }
        case .reminder: BlockingPolicy.status(of: state, at: now, calendar: calendar) == .reminder
        case .emergencyPass: canUseEmergencyPass(in: state, at: now, calendar: calendar)
        }
    }

    /// A new budget counts right away, today's minutes included. A smaller one can end the day, but only for someone who
    /// `confirmed` it, because there's no way back until tomorrow. A bigger one never ends a break or brings back a
    /// budget that is spent.
    ///
    /// Another method ends whatever belongs to the old one, so apps that were open until the next reminder close. What was used
    /// of the budget stays used. Another time until the next reminder only counts once someone goes on, because the screen has
    /// named this one already.
    public static func change(
        to settings: BlockingSettings,
        confirmed: Bool,
        in state: BlockingState,
        at now: Date,
        calendar: Calendar
    ) throws(SessionError) -> BlockingState {
        let budget = settings.dailyBudgetMinutes
        guard budget == state.dailyBudgetMinutes || budgets.contains(budget) && budget.isMultiple(of: budgetStep)
        else { throw .budgetNotOffered }
        guard reminderChoices.contains(settings.reminderMinutes) else { throw .reminderNotOffered }
        guard BlockingPolicy.settingsLock(of: state, at: now, calendar: calendar) == nil else { throw .notAllowedNow }
        guard confirmed || !state.wouldBeSpent(with: settings, at: now, calendar: calendar) else {
            throw .needsConfirmation
        }
        var next = state
        next.settings = settings
        if settings.method != state.method {
            (next.sessionStart, next.sessionEnd, next.pauseEnd, next.emergencyEnd) = (nil, nil, nil, nil)
        }
        return next
    }

    /// How the apps are once these settings count. What can't change now, or would need a yes, leaves everything as it is.
    public static func status(
        with settings: BlockingSettings, in state: BlockingState, at now: Date, calendar: Calendar
    ) -> BlockingStatus {
        let next = try? change(to: settings, confirmed: false, in: state, at: now, calendar: calendar)
        return BlockingPolicy.status(of: next ?? state, at: now, calendar: calendar)
    }
}
