#if DEBUG
import AufblickCore
import Foundation

/// A fixed starting state for previews and UI tests: launch with `-scene pause`.
enum DebugScene: String, CaseIterable {
    case ready, session, pause, limit

    static var fromLaunchArguments: DebugScene? {
        UserDefaults.standard.string(forKey: "scene").flatMap(DebugScene.init)
    }

    func makeModel(now: Date = .now) -> FocusModel {
        let suite = "debug.scene"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        let store = BlockingStateStore(defaults: defaults)
        store.save(state(now: now))
        return FocusModel(store: store, shield: InactiveShield())
    }

    private func state(now: Date) -> BlockingState {
        let today = DayKey(now, calendar: .current)
        var state = BlockingState(budgetDay: today, budgetUsedMinutes: 15)
        switch self {
        case .ready:
            break
        case .session:
            state.sessionStart = now.addingTimeInterval(-4 * 60)
            state.sessionEnd = now.addingTimeInterval(6 * 60)
            state.pauseEnd = now.addingTimeInterval(16 * 60)
        case .pause:
            state.sessionStart = now.addingTimeInterval(-13 * 60)
            state.sessionEnd = now.addingTimeInterval(-3 * 60)
            state.pauseEnd = now.addingTimeInterval(7 * 60)
        case .limit:
            state.budgetUsedMinutes = state.dailyBudgetMinutes
        }
        return state
    }
}
#endif
