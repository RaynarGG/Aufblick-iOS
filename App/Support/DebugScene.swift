import AufblickCore
import FamilyControls
import SwiftUI

/// Lets UI tests choose light or dark: launch with `-appearance dark`. Setting it through
/// `XCUIDevice` had no effect on the simulator. Release builds always follow the system.
enum DebugAppearance {
    static var colorScheme: ColorScheme? {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "appearance") {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
        #else
        return nil
        #endif
    }
}

#if DEBUG

/// A fixed starting state for previews and UI tests: launch with `-scene pause`.
enum DebugScene: String, CaseIterable {
    case setup, ready, session, pause, limit
    /// A break that ends a few seconds after launch.
    case waking

    static var fromLaunchArguments: DebugScene? {
        UserDefaults.standard.string(forKey: "scene").flatMap(DebugScene.init)
    }

    static func makeToday() -> TodayModel {
        TodayModel(store: TodayStore(defaults: emptyDefaults("debug.today")))
    }

    private static func emptyDefaults(_ suite: String) -> UserDefaults {
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    func makeBlocking(now: Date = .now) -> BlockingModel {
        let store = BlockingStateStore(defaults: Self.emptyDefaults("debug.blocking"))
        store.save(state(now: now))
        return BlockingModel(
            gatekeeper: Gatekeeper(store: store, shield: InactiveShield(), calendar: .autoupdatingCurrent),
            protection: Protection(selection: FamilyActivitySelection(), isAuthorized: false, save: { _ in }),
            needsNoSetup: self != .setup)
    }

    private func state(now: Date) -> BlockingState {
        let today = DayKey(now, calendar: .current)
        var state = BlockingState(budgetDay: today, budgetUsedMinutes: 15)
        switch self {
        case .setup, .ready:
            break
        case .session:
            state.sessionStart = now.addingTimeInterval(-4 * 60)
            state.sessionEnd = now.addingTimeInterval(6 * 60)
            state.pauseEnd = now.addingTimeInterval(16 * 60)
        case .pause:
            state.sessionStart = now.addingTimeInterval(-13 * 60)
            state.sessionEnd = now.addingTimeInterval(-3 * 60)
            state.pauseEnd = now.addingTimeInterval(7 * 60)
        case .waking:
            state.sessionStart = now.addingTimeInterval(-10 * 60)
            state.sessionEnd = now.addingTimeInterval(-5 * 60)
            state.pauseEnd = now.addingTimeInterval(15)
        case .limit:
            state.budgetUsedMinutes = state.dailyBudgetMinutes
        }
        return state
    }
}

/// Does nothing, because the simulator has no Screen Time.
struct InactiveShield: AppShield {
    func openApps(from start: Date, until end: Date) {}
    func closeApps() {}
}
#endif
