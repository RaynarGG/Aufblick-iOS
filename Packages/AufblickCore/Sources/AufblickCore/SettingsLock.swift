import Foundation

/// Why method and daily budget can't change right now, and no app can come off the list.
///
/// Changing them would be a way around a break or a spent budget. A session counts too, because its break is already
/// part of the deal, and so does the emergency pass, which only interrupts one of the two. With Reminders there's no such deal.
public enum SettingsLock: Equatable, Sendable {
    case untilBreakEnds(Date)
    /// The budget is spent, or will be as soon as the running session ends.
    case untilTomorrow
}

extension BlockingPolicy {
    /// `nil` while nothing stands in the way of a session, and always with Reminders. Only then can the settings change.
    public static func settingsLock(of state: BlockingState, at now: Date, calendar: Calendar) -> SettingsLock? {
        var moment = now
        while true {
            switch status(of: state, at: moment, calendar: calendar) {
            case .limitReached: return .untilTomorrow
            case .emergency(let end), .session(let end), .pause(let end): moment = end
            case .reminder, .untilReminder: return nil
            case .ready: return moment == now ? nil : .untilBreakEnds(moment)
            }
        }
    }
}
